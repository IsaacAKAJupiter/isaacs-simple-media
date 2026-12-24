import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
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

  /// The categories of each item, as the server has them.
  late Map<String, Set<String>> items;
  late Set<String> trash;
  late Set<String> favourites;
  late List<String> categories;
  late List<String> thumbnails;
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

  Map<String, dynamic> categoryJson(String id, [List<Object>? mediaItems]) => {
    'id': id,
    'name': 'Category $id',
    'description': null,
    'thumbnail': null,
    'createdAt': _date,
    'updatedAt': _date,
    'mediaItems': ?mediaItems,
  };

  Map<String, dynamic> itemJson(String id) => {
    'id': id,
    'fileName': '$id.jpg',
    'extension': 'jpg',
    'size': 1,
    'contentHash': id,
    'mediaType': 'image/jpeg',
    'thumbnailPath': null,
    'createdAt': _date,
    'recycledAt': null,
    'views': 0,
    'favourite': favourites.contains(id),
    'categories': [for (final c in items[id]!) categoryJson(c)],
  };

  /// Answers like the API does. Returns null for a request that fails.
  Object? answer(String method, Uri uri, Map<String, dynamic> body) {
    final visible = items.keys.where((id) => !trash.contains(id));
    switch ((method, uri.pathSegments)) {
      case ('GET', ['category']):
        return categories.map(categoryJson).toList();
      case ('POST', ['category']):
        categories.add(body['name'] as String);
        return categoryJson(body['name'] as String);
      case ('GET', ['media-item', 'page']):
        final category = uri.queryParameters['category'];
        final page = [
          for (final item in visible)
            if (switch (category) {
              'uncategorised' => items[item]!.isEmpty,
              'favourites' => favourites.contains(item),
              _ => items[item]!.contains(category),
            })
              itemJson(item),
        ];
        return {'items': page, 'total': page.length, 'nextCursor': null};
      case ('PATCH', ['category', final id]):
        thumbnails.add('$id ${(body['thumbnail'] as Map)['id']}');
        return categoryJson(id);
      case ('GET', ['media-item', 'uncategorised']):
        return [
          for (final item in visible)
            if (items[item]!.isEmpty) itemJson(item),
        ];
      case (_, ['media-item', final id, _]) when failingIDs.contains(id):
        return null;
      case ('PUT', ['media-item', final id, 'favourite']):
        favourites.add(id);
        return <String, Object>{};
      case ('DELETE', ['media-item', final id, 'favourite']):
        favourites.remove(id);
        return <String, Object>{};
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
      'one': {'a'},
      'two': {'a', 'b'},
      'three': {'a'},
      'loose1': {},
      'loose2': {},
      'loose3': {},
    };
    trash = {};
    favourites = {'one', 'loose1'};
    categories = ['a', 'b', 'c'];
    thumbnails = [];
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
    await tester.tap(finder);
    await settle(tester);
  }

  Finder gridItem(String id) => find.byKey(ValueKey(id));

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

  Future<void> openGrid(WidgetTester tester, String? categoryID) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaGridRoute(categoryID: categoryID, title: 'Grid'),
      ),
    );
    await settle(tester);
  }

  Future<void> select(WidgetTester tester, List<String> ids) async {
    await tester.longPress(gridItem(ids.first));
    await settle(tester);
    for (final id in ids.skip(1)) {
      await tap(tester, gridItem(id));
    }
    expect(find.text('${ids.length} selected'), findsOneWidget);
  }

  Future<void> choose(WidgetTester tester, String action) async {
    await tap(tester, find.byTooltip('More actions'));
    await tap(tester, find.text(action));
  }

  group('multi-select', () {
    testApp('trashes the selection and undoes', (tester) async {
      await openGrid(tester, 'a');
      await select(tester, ['one', 'two']);
      await tap(tester, find.byTooltip('Move to trash'));
      expect(trash, {'one', 'two'});
      expect(find.byType(MediaGridItem), findsOneWidget);
      expect(find.text('Moved 2 items to the trash.'), findsOneWidget);

      await tap(tester, find.text('Undo'));
      expect(trash, isEmpty);
      expect(find.byType(MediaGridItem), findsNWidgets(3));
    });

    testApp('moves to another category, even one it is in', (tester) async {
      await openGrid(tester, 'a');
      await select(tester, ['one', 'two']);
      await choose(tester, 'Move to category');
      expect(find.text('Category a'), findsNothing);
      await tap(tester, find.text('Category b'));
      expect(items['one'], {'b'});
      expect(items['two'], {'b'});
      expect(items['three'], {'a'});
      expect(find.byType(MediaGridItem), findsOneWidget);
      expect(find.text('Grid'), findsOneWidget);
    });

    testApp('adds everything to a new category', (tester) async {
      await openGrid(tester, 'a');
      await select(tester, ['one']);
      await tap(tester, find.byTooltip('Select all'));
      expect(find.text('3 selected'), findsOneWidget);
      await choose(tester, 'Also add to category');
      await tap(tester, find.text('New category'));
      await tester.enterText(find.byType(TextField).last, ' fresh ');
      await tap(tester, find.text('Create'));
      expect(items['one'], {'a', 'fresh'});
      expect(items['two'], {'a', 'b', 'fresh'});
      expect(items['three'], {'a', 'fresh'});
      expect(find.byType(MediaGridItem), findsNWidgets(3));
    });

    testApp('removes from the category and keeps failures', (tester) async {
      failingIDs.add('one');
      await openGrid(tester, 'a');
      await select(tester, ['one', 'three']);
      await choose(tester, 'Remove from this category');
      expect(items['one'], {'a'});
      expect(items['three'], isEmpty);
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('Failed removing some items (1 of 2).'), findsOneWidget);
    });

    testApp('sets a thumbnail from one item only', (tester) async {
      await openGrid(tester, 'a');
      await select(tester, ['one', 'two']);
      await tap(tester, find.byTooltip('More actions'));
      expect(find.text('Set as category thumbnail'), findsNothing);
      await tester.tapAt(const Offset(10, 800));
      await settle(tester);
      await tap(tester, gridItem('two'));
      await choose(tester, 'Set as category thumbnail');
      expect(thumbnails, ['a one']);
    });

    testApp('back clears the selection first', (tester) async {
      await openGrid(tester, null);
      await select(tester, ['loose1']);
      await tap(tester, find.byTooltip('More actions'));
      expect(find.text('Move to category'), findsOneWidget);
      expect(find.text('Remove from this category'), findsNothing);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('1 selected'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('Grid'), findsOneWidget);
    });
  });

  group('quick sort', () {
    testApp('sorts, trashes, skips and undoes', (tester) async {
      await openGrid(tester, null);
      await tap(tester, find.text('Quick sort'));
      expect(find.text('Quick sort (1 of 3)'), findsOneWidget);

      await tap(tester, find.text('Category b'));
      expect(items['loose1'], {'b'});
      await tap(tester, find.text('Trash'));
      expect(trash, {'loose2'});
      await tap(tester, find.text('Skip'));
      expect(find.text('Nothing left to sort. You skipped 1.'), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await tap(tester, find.byTooltip('Undo'));
      }
      expect(find.text('Quick sort (1 of 3)'), findsOneWidget);
      expect(items['loose1'], isEmpty);
      expect(trash, isEmpty);

      await tap(tester, find.text('Category a'));
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(MediaGridItem), findsNWidgets(2));
    });

    testApp('sorts into a new category', (tester) async {
      await openGrid(tester, null);
      await tap(tester, find.text('Quick sort'));
      await tap(tester, find.text('New category'));
      await tester.enterText(find.byType(TextField), 'fresh');
      await tap(tester, find.text('Create'));
      expect(items['loose1'], {'fresh'});
      expect(find.text('Quick sort (2 of 3)'), findsOneWidget);
      expect(find.text('Category fresh'), findsOneWidget);
    });

    testApp('stays on the item when an action fails', (tester) async {
      failingIDs.add('loose1');
      await openGrid(tester, null);
      await tap(tester, find.text('Quick sort'));
      await tap(tester, find.text('Category a'));
      expect(find.text('Quick sort (1 of 3)'), findsOneWidget);
      expect(find.text('That failed. Please try again.'), findsOneWidget);
    });

    testApp('is not offered inside a category', (tester) async {
      await openGrid(tester, 'a');
      expect(find.text('Quick sort'), findsNothing);
    });
  });

  Future<void> openFavourites(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaGridRoute(favourites: true, title: 'Favourites'),
      ),
    );
    await settle(tester);
  }

  testApp('takes an item out of the favourites from the viewer', (
    tester,
  ) async {
    await openFavourites(tester);
    expect(find.byType(MediaGridItem), findsNWidgets(2));
    expect(find.text('Quick sort'), findsNothing);

    await tap(tester, gridItem('one'));
    await tap(tester, find.byTooltip('Remove from favourites'));
    expect(favourites, {'loose1'});
    await tap(tester, find.byTooltip('Add to favourites'));
    expect(favourites, {'one', 'loose1'});
    await tap(tester, find.byTooltip('Remove from favourites'));

    await tap(tester, find.byTooltip('Close'));
    expect(gridItem('one'), findsNothing);
    expect(gridItem('loose1'), findsOneWidget);
  });

  testApp('puts the heart back when changing it fails', (tester) async {
    failingIDs.add('one');
    await openFavourites(tester);
    await tap(tester, gridItem('one'));
    await tap(tester, find.byTooltip('Remove from favourites'));
    expect(find.byTooltip('Remove from favourites'), findsOneWidget);
    expect(find.text('Failed changing the favourite.'), findsWidgets);
    expect(favourites, contains('one'));
  });

  testApp('adds selected items to the favourites', (tester) async {
    await openGrid(tester, 'a');
    await tester.longPress(gridItem('two'));
    await settle(tester);
    await tap(tester, gridItem('three'));
    await tap(tester, find.byTooltip('More actions'));
    await tap(tester, find.text('Add to favourites'));
    expect(favourites, {'one', 'two', 'three', 'loose1'});
    expect(find.byType(MediaGridItem), findsNWidgets(3));
  });

  testApp('adds a favourite to a category without moving it', (tester) async {
    await openFavourites(tester);
    await tester.longPress(gridItem('one'));
    await settle(tester);
    await tap(tester, find.byTooltip('More actions'));
    await tap(tester, find.text('Add to category'));
    await tap(tester, find.text('Category b'));
    expect(items['one'], {'a', 'b'});
    expect(gridItem('one'), findsOneWidget);
  });
}
