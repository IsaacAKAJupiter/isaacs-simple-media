import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/format_bytes.dart';
import 'package:isaacs_simple_media_mobile/routes/stats.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

Map<String, dynamic> _itemJson(String id, int size) => {
  'id': id,
  'fileName': '$id.jpg',
  'extension': 'jpg',
  'size': size,
  'contentHash': id,
  'mediaType': 'image/jpeg',
  'thumbnailPath': null,
  'createdAt': '2026-01-01T00:00:00.000Z',
  'recycledAt': null,
  'views': 0,
  'categories': <Object>[],
};

void main() {
  late HttpServer server;
  late Map<String, int> files;
  late Set<String> trashed;

  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final cacheDirectory = Directory.systemTemp.createTempSync('ism-test-');
  binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (_) async => cacheDirectory.path,
  );
  tearDownAll(() {
    try {
      cacheDirectory.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows can't delete files that the image cache still has open.
    }
  });

  setUp(() async {
    HttpOverrides.global = null;
    files = {'big': 3 * 1024 * 1024, 'middle': 2048, 'small': 10};
    trashed = {};

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      // A kept-alive connection leaves a timer running, which fails the test.
      response.persistentConnection = false;
      final path = request.uri.pathSegments;
      if (path.first == 'static') {
        response.headers.contentType = ContentType('image', 'png');
        response.add(_png);
        await response.close();
        return;
      }

      final left = files.keys.where((id) => !trashed.contains(id)).toList();
      num size(Iterable<String> ids) => ids.fold(0, (s, id) => s + files[id]!);
      Object body = {};
      if (path.first == 'stats') {
        body = {
          'images': {'count': left.length, 'size': size(left)},
          'videos': {'count': 0, 'size': 0},
          'trash': {'count': trashed.length, 'size': size(trashed)},
          'uncategorised': {'count': left.length, 'size': size(left)},
          'generatedSize': 0,
          'totalSize': size(files.keys),
          'diskFree': null,
          'categories': [
            {'id': 'cats', 'name': 'Cats', 'count': 0, 'size': 0},
          ],
        };
      } else if (path.last == 'page') {
        final start = int.parse(request.uri.queryParameters['cursor'] ?? '0');
        expect(request.uri.queryParameters['category'], 'all');
        expect(request.uri.queryParameters['sort'], 'largest');
        final page = left.skip(start).take(2).toList();
        body = {
          'items': [for (final id in page) _itemJson(id, files[id]!)],
          'total': left.length,
          'nextCursor': start + 2 < left.length ? '${start + 2}' : null,
        };
      } else {
        // PATCH or DELETE of /media-item/:id/recycle, as far as this matters.
        final id = path.firstWhere(files.containsKey);
        trashed.contains(id) ? trashed.remove(id) : trashed.add(id);
        body = _itemJson(id, files[id]!);
      }
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode(body));
      await response.close();
    });

    SharedPreferences.setMockInitialValues({
      'api_url': 'http://127.0.0.1:${server.port}',
    });
    await ApiConfig.load();
  });

  tearDown(() => server.close(force: true));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('shows sizes, more files, and trashes with undo', (tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: StatsRoute()));
    await settle(tester);
    expect(find.text('3.0 MB used'), findsOneWidget);
    expect(find.textContaining('free on the server'), findsNothing);
    expect(find.text('Cats'), findsOneWidget);
    expect(find.text('big.jpg'), findsOneWidget);
    expect(find.text('small.jpg'), findsNothing);

    await tester.tap(find.text('Show more'));
    await settle(tester);
    expect(find.text('small.jpg'), findsOneWidget);
    expect(find.text('Show more'), findsNothing);

    await tester.tap(find.byTooltip('Move to trash').first);
    await settle(tester);
    expect(trashed, {'big'});
    expect(find.text('big.jpg'), findsNothing);
    expect(find.text('1 file. Tap to free the space.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(trashed, isEmpty);
    expect(find.text('big.jpg'), findsOneWidget);

    // Runs the image cache's clean-up timer, which would fail the test.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  test('writes sizes', () {
    expect([0, 1023, 1536, 200 * 1024, 5 * 1024 * 1024].map(formatBytes), [
      '0 B',
      '1023 B',
      '1.5 KB',
      '200 KB',
      '5.0 MB',
    ]);
  });
}
