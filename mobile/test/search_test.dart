import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/media_filters.dart';
import 'package:isaacs_simple_media_mobile/routes/media_grid.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_grid_item.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _date = '2026-01-01T00:00:00.000Z';
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

void main() {
  late HttpServer server;

  /// What each request for a page asked for, without the sort and limit.
  late List<Map<String, String>> searches;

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
    searches = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      // A kept-alive connection leaves a timer running, which fails the test.
      response.persistentConnection = false;
      final path = request.uri.path;
      if (path.startsWith('/static')) {
        response.headers.contentType = ContentType('image', 'png');
        response.add(_png);
        await response.close();
        return;
      }

      Object body;
      if (path == '/media-item/page') {
        final query = {...request.uri.queryParameters}
          ..remove('sort')
          ..remove('limit');
        searches.add(query);
        final ids = query['search'] == 'nothing' ? <String>[] : ['a', 'b'];
        body = {
          'items': [
            for (final id in ids)
              {
                'id': id,
                'fileName': id,
                'extension': 'png',
                'size': 1,
                'contentHash': id,
                'mediaType': 'image/png',
                'thumbnailPath': null,
                'createdAt': _date,
                'recycledAt': null,
                'views': 0,
                'categories': <Object>[],
              },
          ],
          'total': ids.length,
          'nextCursor': null,
        };
      } else {
        body = [
          {
            'id': 'cats',
            'name': 'Cats',
            'description': null,
            'thumbnail': null,
            'createdAt': _date,
            'updatedAt': _date,
          },
        ];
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
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('searches with text and filters', (tester) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await settle(tester);
    }

    await tester.pumpWidget(
      const MaterialApp(home: MediaGridRoute(title: 'Search', searching: true)),
    );
    await settle(tester);
    expect(searches, [
      {'category': 'all'},
    ]);
    expect(find.byType(MediaGridItem), findsNWidgets(2));
    expect(find.byTooltip('Upload'), findsNothing);
    expect(find.byTooltip('Shuffle'), findsNothing);

    // Waits until the typing stops.
    searches.clear();
    final field = find.byType(TextField);
    await tester.enterText(field, 'do');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(field, 'dog ');
    await settle(tester);
    expect(searches, [
      {'category': 'all', 'search': 'dog'},
    ]);

    await tap(find.text('Images'));
    await tap(find.text('Videos'));
    await tap(find.text('Favourites'));
    await tap(find.text('Category'));
    await tap(find.text('Cats'));
    expect(tester.testTextInput.isVisible, isFalse);
    expect(searches.last, {
      'category': 'cats',
      'search': 'dog',
      'media': 'videos',
      'favourites': 'true',
    });
    await tap(find.text('Cats'));
    await tap(find.text('Uncategorised'));
    expect(searches.last['category'], 'uncategorised');

    await tap(find.text('Videos'));
    await tap(find.text('Favourites'));
    await tap(find.byTooltip('Delete'));
    await tester.enterText(field, 'nothing');
    await settle(tester);
    expect(searches.last, {'category': 'all', 'search': 'nothing'});
    expect(find.text('Nothing found.'), findsOneWidget);

    await tap(find.byTooltip('Clear'));
    expect(searches.last, {'category': 'all'});

    // The text and filters stay while selecting.
    await tester.longPress(find.byType(MediaGridItem).first);
    await settle(tester);
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tap(find.byTooltip('Clear selection'));
    expect(find.byType(TextField), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
  });

  test('dates include the last day', () {
    final day = DateTime(2026, 1, 31);
    final filters = const MediaFilters().copyWith(
      added: () => DateTimeRange(start: day, end: day),
    );
    expect(filters.from, day.toUtc().toIso8601String());
    expect(filters.to, DateTime(2026, 2, 1).toUtc().toIso8601String());
    expect(filters.copyWith(added: () => null).to, isNull);
  });
}
