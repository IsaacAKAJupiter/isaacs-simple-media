import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/routes/categories.dart';
import 'package:isaacs_simple_media_mobile/routes/duplicates.dart';
import 'package:isaacs_simple_media_mobile/routes/media_viewer.dart';
import 'package:isaacs_simple_media_mobile/widgets/duplicate_group_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _date = '2026-01-01T12:00:00.000Z';
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

void main() {
  late HttpServer server;

  /// The categories of each image, as the server has them.
  late Map<String, Set<String>> items;
  late List<List<String>> groups;
  late Set<String> trash;

  /// The images in each dismissal.
  late Map<String, List<String>> dismissals;
  late int pending;
  final failingIDs = <String>{};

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

  Map<String, dynamic> categoryJson(String id) => {
    'id': id,
    'name': 'Category $id',
    'description': null,
    'thumbnail': null,
    'createdAt': _date,
    'updatedAt': _date,
  };

  Map<String, dynamic> itemJson(String id) => {
    'id': id,
    'fileName': '$id.jpg',
    'extension': 'jpg',
    'size': 2500000,
    'contentHash': id,
    'mediaType': 'image/jpeg',
    'thumbnailPath': null,
    'createdAt': _date,
    'recycledAt': null,
    'views': 0,
    'categories': [for (final c in items[id]!) categoryJson(c)],
  };

  Map<String, dynamic> groupsJson(int offset, int limit) {
    final visible = [
      for (final group in groups)
        if (!dismissals.values.any((ids) => ids.toSet().containsAll(group)))
          [
            for (final id in group)
              if (!trash.contains(id)) id,
          ],
    ].where((group) => group.length > 1).toList();
    return {
      'groups': [
        for (final group in visible.skip(offset).take(limit))
          {
            'images': [
              for (final id in group)
                {'item': itemJson(id), 'width': 1920, 'height': 1080},
            ],
          },
      ],
      'total': visible.length,
      'pending': pending,
    };
  }

  /// Answers like the API does. Returns null for a request that fails.
  Object? answer(String method, Uri uri, Map<String, dynamic> body) {
    switch ((method, uri.pathSegments)) {
      case ('GET', ['category']):
      case ('GET', ['category-tag']):
        return <Object>[];
      case ('GET', ['duplicates']):
        return groupsJson(
          int.parse(uri.queryParameters['offset']!),
          int.parse(uri.queryParameters['limit']!),
        );
      case ('POST', ['duplicates', 'dismissals']):
        final id = 'dismissal${dismissals.length}';
        dismissals[id] = (body['mediaItemIDs'] as List).cast<String>();
        return {'id': id};
      case ('DELETE', ['duplicates', 'dismissals', final id]):
        return dismissals.remove(id);
      case (_, ['media-item', final id, _]) when failingIDs.contains(id):
        return null;
      case ('PATCH', ['media-item', final id, 'recycle']):
        trash.add(id);
        return itemJson(id);
      case ('PATCH', ['media-item', final id, 'un-recycle']):
        trash.remove(id);
        return itemJson(id);
      case ('POST', ['media-item', final id, 'category']):
        return items[id]!.add(body['categoryID'] as String)
            ? itemJson(id)
            : null;
      case ('DELETE', ['media-item', final id, 'category']):
        return items[id]!.remove(body['categoryID']) ? itemJson(id) : null;
    }
    return null;
  }

  setUp(() async {
    HttpOverrides.global = null;
    items = {
      'best': {'a'},
      'small': {'a', 'b'},
      'cropped': {},
    };
    groups = [
      ['best', 'small', 'cropped'],
    ];
    trash = {};
    dismissals = {};
    pending = 0;
    failingIDs.clear();

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      // A kept-alive connection leaves a timer running, which fails the test.
      response.persistentConnection = false;
      if (request.uri.path.startsWith('/static')) {
        response.headers.contentType = ContentType('image', 'png');
        response.add(_png);
      } else {
        final text = await utf8.decodeStream(request);
        final body = text.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(text) as Map<String, dynamic>;
        final result = answer(request.method, request.uri, body);
        if (result == null) response.statusCode = 400;
        response.headers.contentType = ContentType.json;
        response.write(jsonEncode(result ?? {}));
      }
      await response.close();
    });

    SharedPreferences.setMockInitialValues({
      'api_url': 'http://127.0.0.1:${server.port}',
    });
    await ApiConfig.load();
  });

  tearDown(() => server.close(force: true));

  /// Lets real network requests finish, then runs animations. Waits for longer
  /// while a progress bar shows that actions are still running.
  Future<void> settle(WidgetTester tester) async {
    bool working() =>
        find.byType(LinearProgressIndicator).evaluate().isNotEmpty;
    for (var i = 0; i < 12 || (working() && i < 100); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Finishes by running the image cache's clean-up timer, which would fail the
  /// test if it were still waiting.
  void testApp(String description, WidgetTesterCallback callback) {
    testWidgets(description, (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await callback(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 15));
    });
  }

  Future<void> openDuplicates(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: DuplicatesRoute()));
    await settle(tester);
  }

  Finder keep(String id) => find.byKey(ValueKey('keep-$id'));

  Future<void> untickCopies(WidgetTester tester) async {
    await tap(tester, keep('small'));
    await tap(tester, keep('cropped'));
  }

  testApp('opens from the categories and shows details', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CategoriesRoute()));
    await settle(tester);
    await tap(tester, find.byTooltip('More'));
    await tap(tester, find.text('Duplicates'));

    expect(find.text('Duplicates (1)'), findsOneWidget);
    expect(find.text('best.jpg'), findsOneWidget);
    expect(find.text('1920 × 1080, 2.5 MB'), findsNWidgets(3));
    expect(find.text('Jan 1, 2026'), findsNWidgets(3));
    expect(find.text('Category a, Category b'), findsOneWidget);
    expect(find.text('Uncategorised'), findsOneWidget);
    expect(trash, isEmpty);
  });

  testApp('trashes nothing until images are unticked', (tester) async {
    await openDuplicates(tester);
    await tap(tester, find.text('Move to trash'));
    expect(trash, isEmpty);
    expect(find.byType(DuplicateGroupCard), findsOneWidget);
  });

  testApp('keeps one, adds categories and undoes', (tester) async {
    await openDuplicates(tester);
    await untickCopies(tester);
    expect(find.text('Add the kept image to Category b'), findsOneWidget);
    await tap(tester, find.text('Move 2 to trash'));
    expect(trash, {'small', 'cropped'});
    expect(items['best'], {'a', 'b'});
    expect(find.text('No duplicates found.'), findsOneWidget);
    expect(find.text('Moved 2 items to the trash.'), findsOneWidget);

    await tap(tester, find.text('Undo'));
    expect(trash, isEmpty);
    expect(items['best'], {'a'});
    expect(find.byType(DuplicateGroupCard), findsOneWidget);
  });

  testApp('keeps the chosen ones without adding categories', (tester) async {
    await openDuplicates(tester);
    await untickCopies(tester);
    await tap(tester, keep('best'));
    expect(find.text('Choose at least one to keep.'), findsOneWidget);
    await tap(tester, find.text('Move 3 to trash'));
    expect(trash, isEmpty);

    await tap(tester, keep('small'));
    expect(find.textContaining('Add the kept'), findsNothing);
    await tap(tester, keep('cropped'));
    await tap(tester, find.text('Add the kept images to Category a'));
    await tap(tester, find.text('Move 1 to trash'));
    expect(trash, {'best'});
    expect(items['cropped'], isEmpty);
    // The two that were kept still look the same.
    expect(find.text('Duplicates (1)'), findsOneWidget);
    expect(find.text('Move to trash'), findsOneWidget);
  });

  testApp('marks a group as not duplicates and undoes', (tester) async {
    await openDuplicates(tester);
    await tap(tester, find.text('Not duplicates'));
    expect(dismissals.values, [
      ['best', 'small', 'cropped'],
    ]);
    expect(find.text('No duplicates found.'), findsOneWidget);
    expect(trash, isEmpty);

    await tap(tester, find.text('Undo'));
    expect(dismissals, isEmpty);
    expect(find.byType(DuplicateGroupCard), findsOneWidget);
  });

  testApp('trashes nothing when adding a category fails', (tester) async {
    failingIDs.add('best');
    await openDuplicates(tester);
    await untickCopies(tester);
    await tap(tester, find.text('Move 2 to trash'));
    expect(trash, isEmpty);
    expect(find.textContaining('That failed.'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    expect(find.byType(DuplicateGroupCard), findsOneWidget);
  });

  testApp('can undo what was done before a failure', (tester) async {
    failingIDs.add('cropped');
    await openDuplicates(tester);
    await untickCopies(tester);
    await tap(tester, find.text('Move 2 to trash'));
    expect(trash, {'small'});
    expect(
      find.text('That failed. Moved 1 item to the trash.'),
      findsOneWidget,
    );

    await tap(tester, find.text('Undo'));
    expect(trash, isEmpty);
    expect(items['best'], {'a'});
  });

  testApp('opens an image and shows how many are left', (tester) async {
    pending = 7;
    await openDuplicates(tester);
    expect(find.textContaining('Still checking 7 images.'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('view-small')));
    final viewer = tester.widget<MediaViewerRoute>(
      find.byType(MediaViewerRoute),
    );
    expect(viewer.initialIndex, 1);
    expect(find.byTooltip('Move to trash'), findsNothing);
  });

  testApp('shows more groups', (tester) async {
    groups = [];
    for (var i = 0; i < 51; i++) {
      items['x$i'] = {};
      items['y$i'] = {};
      groups.add(['x$i', 'y$i']);
    }
    await openDuplicates(tester);
    expect(find.text('Duplicates (51)'), findsOneWidget);
    expect(find.text('x50.jpg'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Show more'),
      2000,
      maxScrolls: 100,
    );
    await tap(tester, find.text('Show more'));
    await tester.scrollUntilVisible(find.text('x50.jpg'), 300);
    expect(find.text('Show more'), findsNothing);
  });
}
