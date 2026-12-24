import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/routes/categories.dart';
import 'package:isaacs_simple_media_mobile/shuffle_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _date = '2026-01-01T00:00:00.000Z';

void main() {
  late HttpServer server;
  late List<Uri> shuffles;
  late bool fail;

  setUp(() async {
    HttpOverrides.global = null;
    shuffles = [];
    fail = false;

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      Object body = <Object>[];
      if (request.uri.path == '/media-item/shuffle') {
        shuffles.add(request.uri);
        if (fail) request.response.statusCode = 500;
      } else if (request.uri.path == '/category') {
        body = [
          for (final id in ['cats', 'dogs'])
            {
              'id': id,
              'name': id.toUpperCase(),
              'description': null,
              'thumbnail': null,
              'createdAt': _date,
              'updatedAt': _date,
              'mediaItems': <Object>[],
            },
        ];
      } else if (request.uri.path == '/category-tag') {
        body = [
          {'id': 4, 'name': 'Animals', 'colour': '#ffffff'},
        ];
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

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CategoriesRoute()));
    await settle(tester);
  }

  /// A chip in the settings sheet, not the tag on the page behind it.
  Finder chip(String name) => find.widgetWithText(ActionChip, name);

  testWidgets('shuffles everything until settings are changed', (tester) async {
    await open(tester);
    await tap(tester, find.text('Shuffle All'));
    expect(shuffles.single.queryParameters, {'order': 'random'});
    expect(
      find.text('No media matches your shuffle settings.'),
      findsOneWidget,
    );
  });

  testWidgets('uses and remembers the chosen settings', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('Shuffle settings'));
    await tap(tester, find.text('Favour newer'));
    await tap(tester, find.text('Videos only'));
    await tap(tester, find.text('Favourites only'));
    await tap(tester, chip('CATS'));
    await tap(tester, chip('DOGS'));
    await tap(tester, chip('DOGS'));
    await tap(tester, chip('Animals'));
    await tap(tester, chip('Uncategorised'));
    await tap(tester, chip('Uncategorised'));
    await tap(tester, chip('Uncategorised'));
    await tap(tester, find.text('Save'));
    expect(
      find.text(
        'Favour newer · Videos only · Favourites only · 2 included · '
        '1 left out',
      ),
      findsOneWidget,
    );

    await tap(tester, find.text('Shuffle All'));
    expect(shuffles.single.queryParameters, {
      'order': 'newest',
      'media': 'videos',
      'favourites': 'true',
      'includeCategories': 'cats',
      'excludeCategories': 'dogs',
      'includeTags': '4',
    });

    final saved = await ShuffleSettings.load();
    expect(saved.order, 'newest');
    expect(saved.media, 'videos');
    expect(saved.favourites, isTrue);
    expect(saved.includeCategories, ['cats']);
    expect(saved.excludeCategories, ['dogs']);
    expect(saved.includeTags, [4]);
  });

  testWidgets('reset clears the settings, dismissing keeps them', (
    tester,
  ) async {
    await const ShuffleSettings(
      order: 'most-viewed',
      excludeCategories: ['deleted'],
    ).save();
    await open(tester);
    expect(find.text('Favour most viewed · 1 left out'), findsOneWidget);

    await tap(tester, find.byTooltip('Shuffle settings'));
    await tap(tester, find.text('Reset'));
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(find.text('Favour most viewed · 1 left out'), findsOneWidget);

    // Saving drops the category that no longer exists.
    await tap(tester, find.byTooltip('Shuffle settings'));
    await tap(tester, find.text('Save'));
    expect(find.text('Favour most viewed'), findsOneWidget);

    await tap(tester, find.byTooltip('Shuffle settings'));
    await tap(tester, find.text('Reset'));
    await tap(tester, find.text('Save'));
    expect((await ShuffleSettings.load()).summary, '');
  });

  testWidgets('says so when shuffling fails', (tester) async {
    fail = true;
    await open(tester);
    await tap(tester, find.text('Shuffle All'));
    expect(find.text('Failed shuffling.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
