import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/routes/media_viewer.dart';
import 'package:isaacs_simple_media_mobile/routes/trash.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_grid_item.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _date = '2026-01-01T00:00:00.000Z';
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

Map<String, dynamic> _itemJson(String id) => {
  'id': id,
  'fileName': '$id.jpg',
  'extension': 'jpg',
  'size': 1,
  'contentHash': id,
  'mediaType': 'image/jpeg',
  'thumbnailPath': null,
  'createdAt': _date,
  'recycledAt': _date,
  'views': 0,
  'categories': [
    {
      'id': 'category-$id',
      'name': 'Category $id',
      'description': null,
      'thumbnail': null,
      'createdAt': _date,
      'updatedAt': _date,
    },
  ],
};

MediaItemDto _item(String id) => standardSerializers.deserializeWith(
  MediaItemDto.serializer,
  _itemJson(id),
)!;

void main() {
  late HttpServer server;
  late List<String> requests;
  late List<String> trash;
  final failingPaths = <String>{};

  // The image cache asks this plugin where to store its files.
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
    requests = [];
    trash = ['a', 'b', 'c'];
    failingPaths.clear();

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final path = request.uri.path;
      if (path.startsWith('/static')) {
        request.response.persistentConnection = false;
        request.response.headers.contentType = ContentType('image', 'png');
        request.response.add(_png);
        await request.response.close();
        return;
      }
      requests.add('${request.method} $path');

      Object? body = {};
      if (failingPaths.contains(path)) {
        request.response.statusCode = 500;
      } else if (path == '/media-item/recycled') {
        body = trash.map(_itemJson).toList();
      } else {
        body = _itemJson(path.split('/')[2]);
      }
      // A kept-alive connection leaves a timer running, which fails the test.
      request.response.persistentConnection = false;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(body));
      await request.response.close();
    });

    SharedPreferences.setMockInitialValues({
      'api_url': 'http://127.0.0.1:${server.port}',
    });
    await ApiConfig.load();
  });

  tearDown(() => server.close(force: true));

  /// Lets real network requests finish, then runs animations.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Finishes by running the image cache's clean-up timer, which would fail the
  /// test if it were still waiting.
  void testApp(String description, WidgetTesterCallback callback) {
    testWidgets(description, (tester) async {
      await callback(tester);
      await tester.pump(const Duration(seconds: 15));
    });
  }

  Future<void> openViewer(
    WidgetTester tester,
    List<String> ids, {
    int initialIndex = 0,
    void Function(String)? onTrashed,
    void Function(String)? onRestored,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              child: const Text('Open'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MediaViewerRoute(
                    mediaItems: ids.map(_item).toList(),
                    initialIndex: initialIndex,
                    ignoreIncrementViews: true,
                    showCategoryInfo: true,
                    onTrashed: onTrashed,
                    onRestored: onRestored,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await settle(tester);
  }

  testApp('viewer trashes an item, moves on and undoes', (tester) async {
    await openViewer(tester, ['a', 'b']);
    expect(find.text('Category a'), findsOneWidget);

    await tester.tap(find.byTooltip('Move to trash'));
    await settle(tester);
    expect(requests, ['PATCH /media-item/a/recycle']);
    expect(find.text('Category b'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(requests.last, 'PATCH /media-item/a/un-recycle');
    expect(find.text('Category a'), findsOneWidget);
  });

  testApp('viewer shows the previous item after trashing the last one', (
    tester,
  ) async {
    await openViewer(tester, ['a', 'b'], initialIndex: 1);
    await tester.tap(find.byTooltip('Move to trash'));
    await settle(tester);
    expect(find.text('Category a'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(find.text('Category b'), findsOneWidget);
  });

  testApp('viewer closes after its only item and can still undo', (
    tester,
  ) async {
    final events = <String>[];
    await openViewer(
      tester,
      ['a'],
      onTrashed: (id) => events.add('trashed $id'),
      onRestored: (id) => events.add('restored $id'),
    );
    await tester.tap(find.byTooltip('Move to trash'));
    await settle(tester);
    expect(find.byType(MediaViewerRoute), findsNothing);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(events, ['trashed a', 'restored a']);
  });

  testApp('viewer keeps the item when trashing fails', (tester) async {
    failingPaths.add('/media-item/a/recycle');
    await openViewer(tester, ['a', 'b']);
    await tester.tap(find.byTooltip('Move to trash'));
    await settle(tester);

    expect(find.text('Category a'), findsOneWidget);
    expect(find.text('Failed moving item to trash.'), findsOneWidget);
  });

  testApp('trash screen restores the selected item', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TrashRoute()));
    await settle(tester);
    expect(find.text('Trash (3)'), findsOneWidget);

    await tester.tap(find.byType(MediaGridItem).at(1));
    await tester.pump();
    await tester.tap(find.byTooltip('Restore'));
    await settle(tester);

    expect(requests, [
      'GET /media-item/recycled',
      'PATCH /media-item/b/un-recycle',
    ]);
    expect(find.text('Trash (2)'), findsOneWidget);
  });

  testApp('empty trash asks first and keeps items that fail', (tester) async {
    failingPaths.add('/media-item/b');
    await tester.pumpWidget(const MaterialApp(home: TrashRoute()));
    await settle(tester);

    await tester.tap(find.text('Empty trash'));
    await settle(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(requests, ['GET /media-item/recycled']);

    await tester.tap(find.text('Empty trash'));
    await settle(tester);
    await tester.tap(find.text('Delete forever'));
    await settle(tester);
    expect(requests.skip(1), [
      'DELETE /media-item/a',
      'DELETE /media-item/b',
      'DELETE /media-item/c',
    ]);
    expect(find.text('Trash (1)'), findsOneWidget);
    expect(find.text('Failed deleting 1 items.'), findsOneWidget);
  });
}
