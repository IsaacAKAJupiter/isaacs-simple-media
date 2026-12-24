import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/routes/categories.dart';
import 'package:isaacs_simple_media_mobile/routes/upload.dart';
import 'package:isaacs_simple_media_mobile/save_media.dart';
import 'package:isaacs_simple_media_mobile/upload_files.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _date = '2026-01-01T00:00:00.000Z';

void main() {
  late HttpServer server;
  late Directory folder;

  /// The body of every upload, in order.
  late List<String> uploads;

  /// The status to answer an upload with, by file name.
  late Map<String, int> statuses;

  /// Holds back the answers to uploads until it completes.
  Completer<void>? hold;

  setUp(() async {
    HttpOverrides.global = null;
    folder = Directory.systemTemp.createTempSync('ism-upload-');
    uploads = [];
    statuses = {};
    hold = null;
    UploadRoute.stallTimeout = const Duration(seconds: 60);

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      // A kept-alive connection leaves a timer running, which fails the test.
      response.persistentConnection = false;
      response.headers.contentType = ContentType.json;
      Object body = <Object>[];
      if (request.uri.path == '/media-item/upload') {
        final text = latin1.decode(await request.expand((b) => b).toList());
        uploads.add(text);
        await hold?.future;
        final name = RegExp('filename="([^"]*)"').firstMatch(text)!.group(1);
        response.statusCode = statuses[name] ?? 201;
        body = <String, Object>{};
      } else if (request.uri.path == '/category') {
        body = [
          {
            'id': 'cats',
            'name': 'Cats',
            'description': null,
            'thumbnail': null,
            'createdAt': _date,
            'updatedAt': _date,
            'mediaItems': <Object>[],
          },
        ];
      }
      response.write(jsonEncode(body));
      try {
        await response.close();
      } on IOException {
        // The app stopped the upload.
      }
    });

    SharedPreferences.setMockInitialValues({
      'api_url': 'http://127.0.0.1:${server.port}',
    });
    await ApiConfig.load();
  });

  tearDown(() async {
    await server.close(force: true);
    folder.deleteSync(recursive: true);
  });

  UploadFile file(String name) {
    final file = File('${folder.path}/$name')..writeAsStringSync('data $name');
    return UploadFile(name: name, path: file.path);
  }

  /// Lets real network requests finish, then runs animations. Waits for longer
  /// while files are uploading, unless the test holds them back.
  Future<void> settle(WidgetTester tester) async {
    bool uploading() =>
        (hold?.isCompleted ?? true) &&
        find.byType(LinearProgressIndicator).evaluate().isNotEmpty;
    for (var i = 0; i < 15 || (uploading() && i < 150); i++) {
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

  /// Opens the screen from a button that shows what it closes with.
  Future<void> open(
    WidgetTester tester,
    List<UploadFile> files, {
    String? categoryID,
    bool startNow = false,
  }) async {
    var result = 'open';
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => TextButton(
            child: Text(result),
            onPressed: () async {
              final uploaded = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => UploadRoute(
                    files: Future.value(files),
                    categoryID: categoryID,
                    categoryName: categoryID,
                    startNow: startNow,
                  ),
                ),
              );
              setState(() => result = 'closed: $uploaded');
            },
          ),
        ),
      ),
    );
    await tap(tester, find.text('open'));
  }

  testWidgets('uploads to the chosen category', (tester) async {
    await open(tester, [file('a.jpg'), file('b.mp4')]);
    expect(find.text('Uncategorised'), findsOneWidget);
    expect(uploads, isEmpty);

    await tap(tester, find.text('Change'));
    await tap(tester, find.text('Cats'));
    await tap(tester, find.widgetWithText(FilledButton, 'Upload'));
    expect(uploads, hasLength(2));
    expect(uploads[0], contains('name="categoryID"'));
    expect(uploads[0], contains('cats'));
    expect(uploads[0].toLowerCase(), contains('content-type: image/jpeg'));
    expect(uploads[0], contains('data a.jpg'));
    expect(uploads[1].toLowerCase(), contains('content-type: video/mp4'));
    expect(find.text('2 uploaded'), findsOneWidget);

    await tap(tester, find.text('Done'));
    expect(find.text('closed: true'), findsOneWidget);
  });

  testWidgets('leaves out the category without one', (tester) async {
    await open(tester, [file('a.jpg')], startNow: true);
    expect(uploads.single, isNot(contains('categoryID')));
  });

  testWidgets('shows what went wrong and only retries failures', (
    tester,
  ) async {
    statuses = {'b.jpg': 409, 'c.txt': 415, 'd.jpg': 500};
    await open(tester, [
      file('a.jpg'),
      file('b.jpg'),
      file('c.txt'),
      file('d.jpg'),
      const UploadFile(name: 'e.jpg', path: null),
    ], startNow: true);
    expect(uploads, hasLength(4));
    expect(find.text('Uploaded'), findsOneWidget);
    expect(find.text('Already in your library'), findsOneWidget);
    expect(find.text('Not a photo or video'), findsOneWidget);
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text("This file couldn't be read"), findsOneWidget);
    expect(find.text('1 uploaded, 1 already there, 1 failed'), findsOneWidget);

    statuses = {};
    await tap(tester, find.text('Try again'));
    expect(uploads, hasLength(5));
    expect(uploads.last, contains('d.jpg'));
    expect(find.text('2 uploaded, 1 already there'), findsOneWidget);
  });

  testWidgets('stops at the first file when the server is gone', (
    tester,
  ) async {
    await tester.runAsync(() => server.close(force: true));
    await open(tester, [file('a.jpg'), file('b.jpg')], startNow: true);
    await settle(tester);
    expect(find.text("Can't reach the server."), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    expect(find.text('closed: false'), findsOneWidget);
  });

  testWidgets('can be stopped and carried on', (tester) async {
    hold = Completer();
    await open(tester, [file('a.jpg'), file('b.jpg')], startNow: true);
    expect(uploads, hasLength(1));

    await tap(tester, find.byTooltip('Back'));
    expect(find.text('Stop uploading?'), findsOneWidget);
    await tap(tester, find.text('Keep uploading'));
    await tap(tester, find.text('Stop'));
    expect(find.text('Waiting'), findsNWidgets(2));

    hold!.complete();
    await tap(tester, find.text('Try again'));
    expect(find.text('2 uploaded'), findsOneWidget);
  });

  testWidgets('opens for files that are shared to the app', (tester) async {
    const channel = MethodChannel('isaacs_simple_media/shared_files');
    final messenger = tester.binding.defaultBinaryMessenger;
    var waiting = [file('shared.jpg')];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'count') return waiting.length;
      final files = waiting;
      waiting = [];
      return [
        for (final f in files) {'name': f.name, 'path': f.path},
      ];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Future<void> share() => messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('shared')),
      (_) {},
    );

    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CategoriesRoute()));
    await settle(tester);
    expect(find.text('shared.jpg'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    expect(find.text('shared.jpg'), findsNothing);

    // Closing a second main screen must not stop the first from listening.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const CategoriesRoute()),
    );
    await settle(tester);
    navigator.pop();
    await settle(tester);

    waiting = [file('later.jpg')];
    await share();
    await settle(tester);
    expect(find.text('later.jpg'), findsOneWidget);
  });

  test('names saved files safely', () {
    MediaItemDto item(String name, String extension) => MediaItemDto(
      (b) => b
        ..id = 'id'
        ..fileName = name
        ..extension_ = extension
        ..size = 1
        ..contentHash = ''
        ..mediaType = 'image/png'
        ..createdAt = DateTime(2026)
        ..views = 0,
    );
    expect(originalFileName(item('cat.png', 'png')), 'cat.png');
    expect(originalFileName(item('party.gif', 'mp4')), 'party.mp4');
    expect(originalFileName(item('../../a:b.png', 'png')), '_.._a_b.png');
    expect(originalFileName(item('...', 'png')), 'id.png');
    expect(originalFileName(item('no extension', 'png')), 'no extension.png');
  });
}
