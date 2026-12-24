import 'package:material_ui/material_ui.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/routes/media_viewer.dart';
import 'package:isaacs_simple_media_mobile/show_shuffle.dart';
import 'package:isaacs_simple_media_mobile/shuffle_settings.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_grid_item.dart';
import 'package:openapi/openapi.dart';

class MediaGridRoute extends StatefulWidget {
  const MediaGridRoute({super.key, this.categoryID, required this.title});

  final String? categoryID;
  final String title;

  @override
  State<MediaGridRoute> createState() => _MediaGridRouteState();
}

class _MediaGridRouteState extends State<MediaGridRoute> {
  late Future<List<MediaItemDto>> futureMediaItems;
  final Set<String> _trashedIDs = {};

  final categoriesApi = CategoriesApi(ApiConfig.dio(), standardSerializers);
  final mediaItemsApi = MediaItemApi(ApiConfig.dio(), standardSerializers);

  @override
  void initState() {
    super.initState();

    if (widget.categoryID != null) {
      futureMediaItems = _getCategoryMediaItems(widget.categoryID!);
    } else {
      futureMediaItems = _getUncategorisedMediaItems();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Shuffle',
            icon: const Icon(Icons.shuffle),
            onPressed: _shuffle,
          ),
        ],
      ),
      body: FutureBuilder<List<MediaItemDto>>(
        future: futureMediaItems,
        builder: (context, snapshot) {
          final items = _withoutTrashed(snapshot.data ?? []);
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (items.isEmpty) {
            return const Center(child: Text('No media items found.'));
          } else {
            return GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 4,
                mainAxisSpacing: 4,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return MediaGridItem(
                  key: ValueKey(item.id),
                  item: item,
                  onTap: () {
                    _viewMediaItem(context, items, index);
                  },
                );
              },
            );
          }
        },
      ),
    );
  }

  void _viewMediaItem(
    BuildContext context,
    List<MediaItemDto> items,
    int index,
  ) {
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      fullscreenDialog: true,
      pageBuilder: (_, _, _) {
        return MediaViewerRoute(
          mediaItems: items,
          initialIndex: index,
          showCategoryInfo: true,
          onTrashed: _onTrashed,
          onRestored: _onRestored,
        );
      },
      transitionBuilder: (ctx, a1, a2, child) {
        return FadeTransition(opacity: a1, child: child);
      },
      transitionDuration: const Duration(milliseconds: 200),
    );
  }

  Future<void> _shuffle() {
    return showShuffle(
      context,
      () async {
        final settings = await ShuffleSettings.load();
        return settings.shuffleCategory(widget.categoryID);
      },
      emptyMessage: 'No media items to shuffle.',
      onTrashed: _onTrashed,
      onRestored: _onRestored,
    );
  }

  List<MediaItemDto> _withoutTrashed(List<MediaItemDto> items) {
    return items.where((item) => !_trashedIDs.contains(item.id)).toList();
  }

  void _onTrashed(String id) {
    if (mounted) setState(() => _trashedIDs.add(id));
  }

  void _onRestored(String id) {
    if (mounted) setState(() => _trashedIDs.remove(id));
  }

  Future<List<MediaItemDto>> _getCategoryMediaItems(String id) async {
    final response = await categoriesApi.findOne(id: id);
    return response.data?.mediaItems?.toList() ?? [];
  }

  Future<List<MediaItemDto>> _getUncategorisedMediaItems() async {
    final response = await mediaItemsApi.uncategorisedMediaItems();
    return response.data?.toList() ?? [];
  }
}
