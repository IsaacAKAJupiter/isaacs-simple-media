import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/routes/categories.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _date = '2026-01-01T00:00:00.000Z';

Map<String, dynamic> _categoryJson(String id, [List<Object>? mediaItems]) => {
  'id': id,
  'name': 'Category $id',
  'description': null,
  'thumbnail': null,
  'createdAt': _date,
  'updatedAt': _date,
  'tags': <Object>[],
  'mediaItems': ?mediaItems,
};

Map<String, dynamic> _itemJson(String id, List<String> categoryIDs) => {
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
  'categories': [for (final id in categoryIDs) _categoryJson(id)],
};

void main() {
  late HttpServer server;
  late List<String> deletes;
  late List<String> patches;
  late Map<String, List<Object>> categories;
  late bool failDeletes;

  setUp(() async {
    HttpOverrides.global = null;
    deletes = [];
    patches = [];
    failDeletes = false;
    categories = {
      'a': [
        _itemJson('one', ['a']),
        _itemJson('two', ['a', 'b']),
      ],
      'b': [
        _itemJson('two', ['a', 'b']),
      ],
      'c': [],
    };

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      Object body = {};
      if (request.method == 'DELETE') {
        deletes.add(request.uri.toString());
        if (failDeletes) {
          request.response.statusCode = 500;
        } else {
          categories.remove(request.uri.pathSegments.last);
        }
      } else if (request.method == 'PATCH') {
        patches.add(request.uri.toString());
        if (failDeletes) {
          request.response.statusCode = 500;
        } else {
          categories[request.uri.pathSegments[1]] = [];
        }
      } else if (request.uri.path == '/category') {
        body = [
          for (final entry in categories.entries)
            _categoryJson(entry.key, entry.value),
        ];
      } else {
        body = <Object>[];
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

  Future<void> openMenu(WidgetTester tester, String id) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: CategoriesRoute()));
    await settle(tester);
    await tester.tap(find.byTooltip('Options for Category $id'));
    await settle(tester);
  }

  Future<void> openDialog(WidgetTester tester, String id) async {
    await openMenu(tester, id);
    await tester.tap(find.text('Delete category'));
    await settle(tester);
    expect(find.text('Delete "Category $id"?'), findsOneWidget);
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.text('Delete category'));
    await settle(tester);
  }

  testWidgets('keeps the media unless told otherwise', (tester) async {
    await openDialog(tester, 'a');
    expect(
      find.text('What should happen to the 2 items in it?'),
      findsOneWidget,
    );
    await confirm(tester);

    expect(deletes, ['/category/a?media=keep']);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Category a'), findsNothing);
    expect(find.text('Category b'), findsOneWidget);
  });

  testWidgets('moves the media once a category is chosen', (tester) async {
    await openDialog(tester, 'a');
    await tester.tap(find.text('Move to another category'));
    await settle(tester);
    await confirm(tester);
    expect(deletes, isEmpty);

    await tester.tap(find.text('Choose a category'));
    await settle(tester);
    await tester.tap(find.text('Category c').last);
    await settle(tester);
    await confirm(tester);
    expect(deletes, ['/category/a?media=move&moveTo=c']);
  });

  testWidgets('says what goes to the trash', (tester) async {
    await openDialog(tester, 'a');
    expect(
      find.text(
        '1 item goes to the trash. 1 also in other categories stays there.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Move to trash'));
    await settle(tester);
    await confirm(tester);
    expect(deletes, ['/category/a?media=trash&includeShared=false']);
  });

  testWidgets('can trash shared media too', (tester) async {
    await openDialog(tester, 'a');
    expect(find.byType(CheckboxListTile), findsNothing);
    await tester.tap(find.text('Move to trash'));
    await settle(tester);
    await tester.tap(find.text('Also trash 1 in other categories'));
    await settle(tester);
    expect(find.text('2 items go to the trash.'), findsOneWidget);
    await confirm(tester);
    expect(deletes, ['/category/a?media=trash&includeShared=true']);
  });

  testWidgets('trashes all media and keeps the category', (tester) async {
    await openMenu(tester, 'a');
    await tester.tap(find.text('Trash all media'));
    await settle(tester);
    expect(find.textContaining('1 item goes to the trash.'), findsOneWidget);
    await tester.tap(find.text('Move to trash'));
    await settle(tester);

    expect(patches, ['/category/a/recycle-media?includeShared=false']);
    expect(deletes, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Category a'), findsOneWidget);
  });

  testWidgets('needs the checkbox when all media is shared', (tester) async {
    await openMenu(tester, 'b');
    await tester.tap(find.text('Trash all media'));
    await settle(tester);
    await tester.tap(find.text('Move to trash'));
    await settle(tester);
    expect(patches, isEmpty);

    await tester.tap(find.text('Also trash 1 in other categories'));
    await settle(tester);
    await tester.tap(find.text('Move to trash'));
    await settle(tester);
    expect(patches, ['/category/b/recycle-media?includeShared=true']);
  });

  testWidgets('has no trash all for an empty category', (tester) async {
    await openMenu(tester, 'c');
    expect(find.text('Delete category'), findsOneWidget);
    expect(find.text('Trash all media'), findsNothing);
  });

  testWidgets('has no media options for an empty category', (tester) async {
    await openDialog(tester, 'c');
    expect(find.text('This category has no media in it.'), findsOneWidget);
    expect(find.text('Move to trash'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(deletes, isEmpty);
    expect(find.text('Category c'), findsOneWidget);
  });

  testWidgets('stays open when deleting fails', (tester) async {
    failDeletes = true;
    await openDialog(tester, 'a');
    await confirm(tester);
    expect(find.text('Failed deleting the category.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
