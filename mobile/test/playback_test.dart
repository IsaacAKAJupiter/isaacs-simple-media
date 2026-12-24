import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/playback.dart';
import 'package:isaacs_simple_media_mobile/routes/categories.dart';
import 'package:isaacs_simple_media_mobile/routes/media_grid.dart';
import 'package:isaacs_simple_media_mobile/routes/media_viewer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _date = '2026-01-01T00:00:00.000Z';
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

Map<String, dynamic> _category(String id) => {
  'id': id,
  'name': 'Category $id',
  'description': null,
  'thumbnail': null,
  'createdAt': _date,
  'updatedAt': _date,
};

void main() {
  late HttpServer server;
  late List<String> requests;

  /// The saved positions of the videos `v1` and `v2`, the last played first.
  late Map<String, num?> positions;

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
    'fileName': id,
    'extension': 'x',
    'size': 1,
    'contentHash': id,
    'mediaType': id.startsWith('v') ? 'video/mp4' : 'image/png',
    'thumbnailPath': null,
    'createdAt': _date,
    'recycledAt': null,
    'views': 0,
    'playbackPosition': positions[id],
    'playbackDuration': positions[id] == null ? null : 1000,
    'categories': [
      if (id == 'a') ...[_category('x'), _category('y')],
    ],
  };
  MediaItemDto item(String id) => standardSerializers.deserializeWith(
    MediaItemDto.serializer,
    itemJson(id),
  )!;

  setUp(() async {
    HttpOverrides.global = null;
    requests = [];
    positions = {'v1': 500, 'v2': 250};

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

      final text = await utf8.decodeStream(request);
      Object body = <Object>[];
      if (path.first == 'media-item') {
        if (path.last == 'page') {
          final watching =
              request.uri.queryParameters['category'] == continueWatchingID;
          final ids = [
            for (final MapEntry(:key, :value) in positions.entries)
              if (watching && value != null) key,
          ];
          final limit = int.parse(request.uri.queryParameters['limit']!);
          body = {
            'items': ids.take(limit).map(itemJson).toList(),
            'total': ids.length,
            'nextCursor': null,
          };
        } else {
          requests.add('${request.method} ${path.sublist(1).join('/')} $text');
          final id = path[1];
          if (path.last == 'playback') {
            final position = request.method == 'DELETE'
                ? 1000
                : (jsonDecode(text) as Map)['position'] as num;
            positions[id] = position < 950 ? position : null;
          }
          body = itemJson(id);
        }
      }
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode(body));
      await response.close();
    });

    SharedPreferences.setMockInitialValues({
      'api_url': 'http://127.0.0.1:${server.port}',
      'slideshow_seconds': 3,
    });
    await ApiConfig.load();
  });

  tearDown(() => server.close(force: true));

  /// Lets real network requests finish, while little time passes in the app.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  void testApp(String description, WidgetTesterCallback callback) {
    testWidgets(description, (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await callback(tester);
      // Runs the image cache's clean-up timer, which would fail the test.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 15));
    });
  }

  Future<void> openViewer(WidgetTester tester, List<String> ids) async {
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MediaViewerRoute(
                  mediaItems: ids.map(item).toList(),
                  initialIndex: 0,
                  showCategoryInfo: true,
                  currentCategoryID: 'y',
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await settle(tester);
    // Loading a picture and opening a screen take a while.
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
  }

  int page(WidgetTester tester) =>
      tester.widget<PageView>(find.byType(PageView)).controller!.page!.round();

  // One test, as the image cache only loads pictures during the first one.
  testApp('plays a slideshow', (tester) async {
    // The video can't be played here, so it is shown like a picture.
    await openViewer(tester, ['a', 'v1', 'c']);
    expect(requests, ['PATCH a/views ']);
    await tester.pump(const Duration(seconds: 10));
    expect(page(tester), 0);

    await tester.tap(find.byTooltip('Play slideshow'));
    await settle(tester);
    expect(page(tester), 0);
    for (final expected in [1, 2, 0, 1]) {
      await tester.pump(const Duration(seconds: 3));
      await settle(tester);
      expect(page(tester), expected);
    }
    expect(requests.where((r) => r.contains('views')), hasLength(1));

    // Tapping shows the buttons again.
    await tester.tapAt(const Offset(200, 600));
    await settle(tester);
    await tester.tap(find.byTooltip('Pause slideshow'));
    await settle(tester);
    expect(page(tester), 1);
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);
    expect(page(tester), 1);

    // Picks another time, which is remembered.
    await tester.tap(find.byTooltip('More'));
    await settle(tester);
    await tester.tap(find.text('Slideshow time: 3 seconds'));
    await settle(tester);
    await tester.tap(find.text('10 seconds'));
    await settle(tester);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('slideshow_seconds'), 10);

    await tester.tap(find.byTooltip('Play slideshow'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 8));
    await settle(tester);
    expect(page(tester), 1);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(page(tester), 2);
  });

  testApp('category names open the category', (tester) async {
    await openViewer(tester, ['a', 'b']);
    expect(find.text('Category y'), findsOneWidget);
    await tester.tap(find.text('Category x'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MediaViewerRoute), findsNothing);
    final grid = tester.widget<MediaGridRoute>(find.byType(MediaGridRoute));
    expect((grid.categoryID, grid.title), ('x', 'Category x'));

    // The category it was opened from is behind the viewer already.
    await openViewer(tester, ['a', 'b']);
    await tester.ensureVisible(find.text('Category y'));
    await tester.tap(find.text('Category y'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MediaViewerRoute), findsNothing);
    expect(find.byType(MediaGridRoute), findsNothing);
  });

  testApp('lists unfinished videos and forgets them', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CategoriesRoute()));
    await settle(tester);
    expect(find.text('2 unfinished videos'), findsOneWidget);
    await tester.tap(find.text('Continue watching'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    final bars = tester.widgetList<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bars.map((b) => b.value), [0.5, 0.25]);
    expect(find.byTooltip('Sort'), findsNothing);

    await tester.longPress(find.byKey(const ValueKey('v1')));
    await settle(tester);
    await tester.tap(find.byTooltip('More actions'));
    await settle(tester);
    await tester.tap(find.text('Remove from continue watching'));
    await settle(tester);
    expect(requests, ['DELETE v1/playback ']);
    expect(find.byKey(const ValueKey('v1')), findsNothing);
    expect(find.byKey(const ValueKey('v2')), findsOneWidget);

    Navigator.of(tester.element(find.byType(MediaGridRoute))).pop();
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.text('1 unfinished video'), findsOneWidget);
  });

  group('PlaybackSaver', () {
    void play(
      PlaybackSaver saver,
      double position, {
      bool isPlaying = true,
      int duration = 1000,
    }) {
      saver.update(
        position: Duration(milliseconds: (position * 1000).round()),
        duration: Duration(seconds: duration),
        isPlaying: isPlaying,
        isLooping: true,
      );
    }

    Iterable<String> saves() => requests.where((r) => r.startsWith('PUT'));

    test('saves when pausing and closing', () async {
      final changed = <num?>[];
      final saver = PlaybackSaver(
        'v1',
        onChanged: (item) => changed.add(item.playbackPosition),
      );
      expect(await saver.load(), const Duration(seconds: 500));
      play(saver, 500);
      play(saver, 510);
      expect(saves(), isEmpty);
      play(saver, 511, isPlaying: false);
      play(saver, 511, isPlaying: false);
      play(saver, 520.5);
      saver.stop();
      play(saver, 700, isPlaying: false);
      await PlaybackSaver.settled;
      expect(changed, [511, 520.5]);
      expect(saves(), hasLength(2));

      final next = PlaybackSaver('v1');
      expect(await next.load(), const Duration(milliseconds: 520500));
      next.stop();
      await PlaybackSaver.settled;
      expect(saves(), hasLength(2));
    });

    test('counts a video as finished when it starts over', () async {
      final saver = PlaybackSaver('v2');
      await saver.load();
      play(saver, 999.5);
      play(saver, 0.1);
      play(saver, 300);
      play(saver, 300, isPlaying: false);
      saver.stop();
      await PlaybackSaver.settled;
      expect(positions['v2'], isNull);
      expect(saves(), hasLength(1));
    });

    test('ignores short videos', () async {
      final saver = PlaybackSaver('v3');
      await saver.load();
      play(saver, 50, duration: 60);
      saver.stop();
      await PlaybackSaver.settled;
      expect(saves(), isEmpty);
    });
  });
}
