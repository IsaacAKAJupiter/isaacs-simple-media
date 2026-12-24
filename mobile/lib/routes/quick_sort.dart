import 'package:cached_network_image/cached_network_image.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/widgets/new_category_dialog.dart';
import 'package:isaacs_simple_media_mobile/widgets/zoomable_video_player.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';
import 'package:photo_view/photo_view.dart';

/// What was done with an item, so that it can be undone. A skipped item is not
/// trashed and has no category.
typedef _Step = ({String? categoryID, bool trashed});

/// Shows uncategorised media one at a time, to put each in a category with one
/// tap.
class QuickSortRoute extends StatefulWidget {
  const QuickSortRoute({super.key});

  @override
  State<QuickSortRoute> createState() => _QuickSortRouteState();
}

class _QuickSortRouteState extends State<QuickSortRoute> {
  final _categoriesApi = CategoriesApi(ApiConfig.dio(), standardSerializers);
  final _mediaItemsApi = MediaItemApi(ApiConfig.dio(), standardSerializers);

  List<MediaItemDto>? _items;
  List<CategoryDto> _categories = [];
  Object? _error;
  bool _working = false;

  /// One step for each item before the current one.
  final List<_Step> _steps = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (items, categories) = await (
        _mediaItemsApi.uncategorisedMediaItems(),
        _categoriesApi.findAll(includeMedia: false),
      ).wait;
      if (!mounted) return;
      setState(() {
        _items = items.data?.toList() ?? [];
        _categories = categories.data?.toList() ?? [];
        _sortCategories();
      });
    } catch (e) {
      debugPrint('Error loading quick sort: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  void _sortCategories() {
    _categories.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
  }

  AddOrRemoveSingleCategoryDto _categoryBody(String id) =>
      AddOrRemoveSingleCategoryDto((b) => b..categoryID = id);

  Future<bool> _run(Future<void> Function() action) async {
    if (_working) return false;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _working = true);
    try {
      await action();
      return true;
    } catch (e) {
      debugPrint('Quick sort action failed: $e');
      messenger.clearSnackBars();
      messenger.showSnackBar(
        const SnackBar(content: Text('That failed. Please try again.')),
      );
      return false;
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _addTo(CategoryDto category) async {
    final item = _items![_steps.length];
    final done = await _run(
      () => _mediaItemsApi.addMediaItemToCategory(
        id: item.id,
        addOrRemoveSingleCategoryDto: _categoryBody(category.id),
      ),
    );
    if (!done || !mounted) return;
    setState(() => _steps.add((categoryID: category.id, trashed: false)));
  }

  Future<void> _trash() async {
    final item = _items![_steps.length];
    final done = await _run(() => _mediaItemsApi.recycleMediaItem(id: item.id));
    if (!done || !mounted) return;
    setState(() => _steps.add((categoryID: null, trashed: true)));
  }

  void _skip() {
    setState(() => _steps.add((categoryID: null, trashed: false)));
  }

  Future<void> _undo() async {
    final step = _steps.last;
    final item = _items![_steps.length - 1];
    final done = await _run(() async {
      if (step.trashed) {
        await _mediaItemsApi.unRecycleMediaItem(id: item.id);
      } else if (step.categoryID != null) {
        await _mediaItemsApi.removeMediaItemFromCategory(
          id: item.id,
          addOrRemoveSingleCategoryDto: _categoryBody(step.categoryID!),
        );
      }
    });
    if (done && mounted) setState(_steps.removeLast);
  }

  Future<void> _addToNewCategory() async {
    final category = await showDialog<CategoryDto>(
      context: context,
      builder: (context) => const NewCategoryDialog(),
    );
    if (category == null || !mounted) return;
    setState(() {
      _categories.add(category);
      _sortCategories();
    });
    await _addTo(category);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? [];
    final index = _steps.length;
    final hasItem = index < items.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          hasItem
              ? 'Quick sort (${index + 1} of ${items.length})'
              : 'Quick sort',
        ),
        actions: [
          IconButton(
            tooltip: 'Undo',
            icon: const Icon(Icons.undo),
            onPressed: _steps.isEmpty || _working ? null : _undo,
          ),
        ],
        bottom: _working
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: SafeArea(child: _buildBody(hasItem ? items[index] : null)),
    );
  }

  Widget _buildBody(MediaItemDto? item) {
    if (_error != null) return Center(child: Text('Error: $_error'));
    if (_items == null) return const Center(child: CircularProgressIndicator());
    if (item == null) {
      final skipped = _steps
          .where((s) => !s.trashed && s.categoryID == null)
          .length;
      return Center(
        child: Text(
          skipped == 0
              ? 'Nothing left to sort.'
              : 'Nothing left to sort. You skipped $skipped.',
        ),
      );
    }

    return Column(
      children: [
        Expanded(child: ClipRect(child: _buildMedia(item))),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.3,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.add),
                  label: const Text('New category'),
                  onPressed: _working ? null : _addToNewCategory,
                ),
                for (final category in _categories)
                  ActionChip(
                    label: Text(category.name),
                    onPressed: _working ? null : () => _addTo(category),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Trash'),
                  onPressed: _working ? null : _trash,
                ),
              ),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.skip_next),
                  label: const Text('Skip'),
                  onPressed: _working ? null : _skip,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMedia(MediaItemDto item) {
    if (item.mediaType.startsWith('video/')) {
      return ZoomableVideoPlayer(
        key: ValueKey(item.id),
        videoUrl: '${ApiConfig.baseUrl}/static/hls/${item.id}/stream.m3u8',
        shouldPlay: true,
        onScaleChanged: (_) {},
      );
    }

    return PhotoView(
      key: ValueKey(item.id),
      imageProvider: CachedNetworkImageProvider(
        '${ApiConfig.baseUrl}/static/${item.id}.${item.extension_}',
      ),
      minScale: PhotoViewComputedScale.contained,
      maxScale: PhotoViewComputedScale.covered * 2,
    );
  }
}
