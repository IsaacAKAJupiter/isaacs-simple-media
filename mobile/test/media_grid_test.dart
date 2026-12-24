import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/routes/media_grid.dart';
import 'package:isaacs_simple_media_mobile/routes/media_viewer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _date = '2026-01-01T00:00:00.000Z';
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

void main() {
  late HttpServer server;

  /// All items in the category, in the order of the oldest first.
  late List<String> items;
  late Set<String> trash;

  /// The sort, cursor and limit of each request for a page.
  late List<(String?, String?, String?)> pages;

  late bool failMore;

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

  Map<String, dynamic> itemJson(String id) => {
    'id': id,
    'fileName': '$id.jpg',
    'extension': 'jpg',
    'size': 1,
    'contentHash': id,
    'mediaType': 'image/jpeg',
    'thumbnailPath': id.startsWith('plain') ? null : 'thumbnails/$id.webp',
    'createdAt': _date,
    'recycledAt': null,
    'views': 0,
    'categories': <Object>[],
  };

  Object? answer(String method, Uri uri) {
    switch ((method, uri.pathSegments)) {
      case ('GET', ['media-item', 'page']):
        final query = uri.queryParameters;
        final cursor = query['cursor'];
        pages.add((query['sort'], cursor, query['limit']));
        if (cursor != null && failMore) return null;

        final visible = items.where((id) => !trash.contains(id)).toList();
        final sorted = query['sort'] == 'oldest'
            ? visible
            : visible.reversed.toList();
        // The cursor is the last item, which may be in the trash by now.
        final rest = cursor == null
            ? sorted
            : sorted.where(
                (id) => query['sort'] == 'oldest'
                    ? items.indexOf(id) > items.indexOf(cursor)
                    : items.indexOf(id) < items.indexOf(cursor),
              );
        final page = rest.take(int.parse(query['limit']!)).toList();
        return {
          'items': page.map(itemJson).toList(),
          'total': visible.length,
          'nextCursor': page.length < rest.length ? page.last : null,
        };
      case ('PATCH', ['media-item', final id, 'recycle']):
        trash.add(id);
        return itemJson(id);
      case ('PATCH', ['media-item', final id, 'un-recycle']):
        trash.remove(id);
        return itemJson(id);
      case ('PATCH', ['media-item', final id, 'views']):
        return itemJson(id);
    }
    return null;
  }

  String id(int number) => 'item${'$number'.padLeft(3, '0')}';

  setUp(() async {
    HttpOverrides.global = null;
    items = [for (var i = 1; i <= 130; i++) id(i)];
    trash = {};
    pages = [];
    failMore = false;

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      // A kept-alive connection leaves a timer running, which fails the test.
      response.persistentConnection = false;
      final path = request.uri.path;
      if (path.startsWith('/static')) {
        response.headers.contentType = ContentType('image', 'png');
        response.add(_png);
      } else {
        await request.drain<void>();
        final result = answer(request.method, request.uri);
        if (result == null) response.statusCode = 400;
        response.headers.contentType = ContentType.json;
        response.write(jsonEncode(result ?? {}));
      }
      await response.close();
    });

    SharedPreferences.setMockInitialValues({
      'api_url': 'http://127.0.0.1:${server.port}',
      'media_sort': 'oldest',
    });
    await ApiConfig.load();
  });

  tearDown(() => server.close(force: true));

  /// Lets real network requests finish, then runs animations. Waits for longer
  /// while a progress bar shows that actions are still running.
  Future<void> settle(WidgetTester tester) async {
    bool working() =>
        find.byType(LinearProgressIndicator).evaluate().isNotEmpty;
    for (var i = 0; i < 40 || (working() && i < 1500); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  Finder gridItem(int number) => find.byKey(ValueKey(id(number)));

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

  Future<void> openGrid(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaGridRoute(key: UniqueKey(), categoryID: 'a', title: 'Grid'),
      ),
    );
    await settle(tester);
  }

  Future<void> scrollToEnd(WidgetTester tester) async {
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await settle(tester);
  }

  group('paging', () {
    testApp('loads a page at a time while scrolling', (tester) async {
      await openGrid(tester);
      expect(pages, [('oldest', null, '60')]);

      await scrollToEnd(tester);
      expect(pages, hasLength(2));
      expect(pages.last, ('oldest', id(60), '60'));

      await scrollToEnd(tester);
      expect(pages, hasLength(3));
      await scrollToEnd(tester);
      expect(gridItem(130), findsOneWidget);
      // Images that are loading show a spinner too.
      expect(
        find.descendant(
          of: find.byType(SliverList),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      expect(pages, hasLength(3));
    });

    testApp('offers to try again when a page fails', (tester) async {
      failMore = true;
      await openGrid(tester);
      await scrollToEnd(tester);
      await scrollToEnd(tester);
      expect(pages, hasLength(2));

      failMore = false;
      await tap(tester, find.text('Failed loading more. Try again'));
      expect(pages, hasLength(3));
      expect(gridItem(61), findsOneWidget);
    });

    testApp('selects, trashes and restores everything', (tester) async {
      items = items.sublist(0, 70);
      await openGrid(tester);
      await tester.longPress(gridItem(1));
      await settle(tester);
      await tap(tester, find.byTooltip('Select all'));
      expect(find.text('70 selected'), findsOneWidget);

      await tap(tester, find.byTooltip('Move to trash'));
      expect(trash, items.toSet());
      expect(find.text('No media items found.'), findsOneWidget);

      // The message may still be sliding into view.
      await settle(tester);
      await tester.tap(find.text('Undo'));
      for (var i = 0; i < 40 && trash.isNotEmpty; i++) {
        await settle(tester);
      }
      await settle(tester);
      expect(trash, isEmpty);
      expect(gridItem(1), findsOneWidget);
    });

    testApp('selects nothing more when not everything loads', (tester) async {
      failMore = true;
      await openGrid(tester);
      await tester.longPress(gridItem(1));
      await settle(tester);
      await tap(tester, find.byTooltip('Select all'));
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('Failed loading everything to select.'), findsOneWidget);
    });

    testApp('keeps what was loaded after an action', (tester) async {
      await openGrid(tester);
      await scrollToEnd(tester);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await settle(tester);
      await tester.longPress(gridItem(61));
      await settle(tester);
      pages.clear();
      await tap(tester, find.byTooltip('Move to trash'));
      expect(pages.first, ('oldest', null, '120'));
      expect(gridItem(61), findsNothing);
      expect(gridItem(62), findsOneWidget);
    });

    testApp('the viewer goes on past the loaded items', (tester) async {
      await openGrid(tester);
      await scrollToEnd(tester);
      // Forget the second page, by loading the grid again.
      await openGrid(tester);
      expect(pages.last, ('oldest', null, '60'));

      await tap(tester, gridItem(1));
      final viewer = find.byType(MediaViewerRoute);
      expect(viewer, findsOneWidget);
      final controller = tester
          .widget<PageView>(
            find.descendant(of: viewer, matching: find.byType(PageView)),
          )
          .controller!;
      for (final last in [59, 119]) {
        controller.jumpToPage(last);
        await settle(tester);
        expect(controller.page, last);
        await tester.fling(viewer, const Offset(-300, 0), 1000);
        await settle(tester);
        expect(controller.page, last + 1);
      }
      controller.jumpToPage(129);
      await settle(tester);
      expect(find.byKey(ValueKey('${id(130)}_129')), findsOneWidget);

      // Trashing the last item moves to the one before it.
      await tap(tester, find.byTooltip('Move to trash'));
      expect(trash, {id(130)});
      expect(controller.page, 128);
      await tap(tester, find.text('Undo').last);
      expect(trash, isEmpty);
      expect(controller.page, 129);
    });
  });

  testApp('sorts and remembers the order', (tester) async {
    await openGrid(tester);
    expect(gridItem(1), findsOneWidget);

    await tap(tester, find.byTooltip('Sort'));
    for (final label in [
      'Newest',
      'Oldest',
      'Most viewed',
      'Least viewed',
      'Name',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tap(tester, find.text('Newest'));
    expect(gridItem(130), findsOneWidget);
    expect(gridItem(1), findsNothing);

    await openGrid(tester);
    expect(pages.last, ('newest', null, '60'));
  });

  group('thumbnails', () {
    List<CachedNetworkImage> images(WidgetTester tester) => tester
        .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
        .toList();
    String path(CachedNetworkImage image) => Uri.parse(image.imageUrl).path;

    testApp('are used instead of the original', (tester) async {
      items = ['thumb1', 'plain1'];
      await openGrid(tester);
      expect(images(tester).map(path), [
        '/static/thumbnails/thumb1.webp',
        '/static/plain1.jpg',
      ]);
    });

    testApp('fall back to the original', (tester) async {
      items = ['thumb1', 'plain1'];
      await openGrid(tester);
      final context = tester.element(find.byType(CachedNetworkImage).first);
      final [thumbnail, original] = [
        for (final image in images(tester))
          image.errorWidget!(context, image.imageUrl, 'Not found'),
      ];
      expect(path(thumbnail as CachedNetworkImage), '/static/thumb1.jpg');
      expect(original, isA<Icon>());
    });
  });
}
