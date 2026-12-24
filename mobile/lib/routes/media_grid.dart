import 'package:material_ui/material_ui.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/routes/media_viewer.dart';
import 'package:isaacs_simple_media_mobile/routes/quick_sort.dart';
import 'package:isaacs_simple_media_mobile/routes/upload.dart';
import 'package:isaacs_simple_media_mobile/show_shuffle.dart';
import 'package:isaacs_simple_media_mobile/shuffle_settings.dart';
import 'package:isaacs_simple_media_mobile/upload_files.dart';
import 'package:isaacs_simple_media_mobile/widgets/category_picker_sheet.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_grid_item.dart';
import 'package:openapi/openapi.dart';

class MediaGridRoute extends StatefulWidget {
  const MediaGridRoute({
    super.key,
    this.categoryID,
    this.favourites = false,
    required this.title,
  });

  final String? categoryID;

  /// Whether to show the favourites instead of a category.
  final bool favourites;
  final String title;

  @override
  State<MediaGridRoute> createState() => _MediaGridRouteState();
}

class _MediaGridRouteState extends State<MediaGridRoute> {
  List<MediaItemDto>? _items;
  Object? _error;
  bool _isWorking = false;
  final Set<String> _selectedIDs = {};

  /// Items trashed since the last load.
  final Set<String> _trashedIDs = {};

  final categoriesApi = CategoriesApi(ApiConfig.dio(), standardSerializers);
  final mediaItemsApi = MediaItemApi(ApiConfig.dio(), standardSerializers);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final categoryID = widget.categoryID;
      final List<MediaItemDto> items;
      if (categoryID != null) {
        final response = await categoriesApi.findOne(id: categoryID);
        items = response.data?.mediaItems?.toList() ?? [];
      } else if (widget.favourites) {
        final response = await mediaItemsApi.favouriteMediaItems();
        items = response.data?.toList() ?? [];
      } else {
        final response = await mediaItemsApi.uncategorisedMediaItems();
        items = response.data?.toList() ?? [];
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
        _trashedIDs.clear();
        _selectedIDs.retainAll(items.map((i) => i.id));
      });
    } catch (e) {
      debugPrint('Error loading media: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = (_items ?? [])
        .where((item) => !_trashedIDs.contains(item.id))
        .where((item) => !widget.favourites || (item.favourite ?? false))
        .toList();
    final hasSelection = _selectedIDs.isNotEmpty;

    return PopScope(
      canPop: !hasSelection && !_isWorking,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isWorking) setState(_selectedIDs.clear);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            hasSelection ? '${_selectedIDs.length} selected' : widget.title,
          ),
          leading: hasSelection
              ? IconButton(
                  tooltip: 'Clear selection',
                  icon: const Icon(Icons.close),
                  onPressed: _isWorking
                      ? null
                      : () => setState(_selectedIDs.clear),
                )
              : null,
          actions: hasSelection
              ? _buildSelectionActions(items)
              : [
                  if (widget.categoryID == null &&
                      !widget.favourites &&
                      items.isNotEmpty)
                    TextButton(
                      onPressed: _quickSort,
                      child: const Text('Quick sort'),
                    ),
                  if (!widget.favourites)
                    IconButton(
                      tooltip: 'Upload',
                      icon: const Icon(Icons.upload),
                      onPressed: _upload,
                    ),
                  IconButton(
                    tooltip: 'Shuffle',
                    icon: const Icon(Icons.shuffle),
                    onPressed: _shuffle,
                  ),
                ],
          bottom: _isWorking
              ? const PreferredSize(
                  preferredSize: Size.fromHeight(4),
                  child: LinearProgressIndicator(),
                )
              : null,
        ),
        body: _buildBody(items),
      ),
    );
  }

  List<Widget> _buildSelectionActions(List<MediaItemDto> items) {
    final inCategory = widget.categoryID != null;

    return [
      IconButton(
        tooltip: 'Select all',
        icon: const Icon(Icons.select_all),
        onPressed: _isWorking
            ? null
            : () => setState(() => _selectedIDs.addAll(items.map((i) => i.id))),
      ),
      IconButton(
        tooltip: 'Move to trash',
        icon: const Icon(Icons.delete_outline),
        onPressed: _isWorking ? null : _trashSelected,
      ),
      PopupMenuButton<void>(
        tooltip: 'More actions',
        enabled: !_isWorking,
        itemBuilder: (context) => [
          PopupMenuItem(
            onTap: () => _setSelectedFavourite(!widget.favourites),
            child: Text(
              widget.favourites
                  ? 'Remove from favourites'
                  : 'Add to favourites',
            ),
          ),
          PopupMenuItem(
            onTap: () => _addSelectedToCategory(move: !widget.favourites),
            child: Text(
              widget.favourites ? 'Add to category' : 'Move to category',
            ),
          ),
          if (inCategory) ...[
            PopupMenuItem(
              onTap: () => _addSelectedToCategory(move: false),
              child: const Text('Also add to category'),
            ),
            PopupMenuItem(
              onTap: _removeSelectedFromCategory,
              child: const Text('Remove from this category'),
            ),
            if (_selectedIDs.length == 1)
              PopupMenuItem(
                onTap: _setAsThumbnail,
                child: const Text('Set as category thumbnail'),
              ),
          ],
        ],
      ),
    ];
  }

  Widget _buildBody(List<MediaItemDto> items) {
    if (_items == null) {
      return Center(
        child: _error == null
            ? const CircularProgressIndicator()
            : Text('Error: $_error'),
      );
    }
    if (items.isEmpty) {
      return const Center(child: Text('No media items found.'));
    }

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
          selected: _selectedIDs.contains(item.id),
          onTap: () => _selectedIDs.isEmpty
              ? _viewMediaItem(items, index)
              : _toggleSelected(item.id),
          onLongPress: () => _toggleSelected(item.id),
        );
      },
    );
  }

  void _toggleSelected(String id) {
    if (_isWorking) return;
    setState(() {
      if (!_selectedIDs.remove(id)) _selectedIDs.add(id);
    });
  }

  void _viewMediaItem(List<MediaItemDto> items, int index) {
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
          onFavouriteChanged: _onFavouriteChanged,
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
        return widget.favourites
            ? settings.shuffleFavourites()
            : settings.shuffleCategory(widget.categoryID);
      },
      emptyMessage: 'No media items to shuffle.',
      onTrashed: _onTrashed,
      onRestored: _onRestored,
      onFavouriteChanged: _onFavouriteChanged,
    );
  }

  Future<void> _upload() async {
    final files = await pickUploadFiles();
    if (files.isEmpty || !mounted) return;
    final uploaded = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => UploadRoute(
          files: Future.value(files),
          categoryID: widget.categoryID,
          categoryName: widget.categoryID == null ? null : widget.title,
          startNow: true,
        ),
      ),
    );
    if (uploaded == true && mounted) await _load();
  }

  Future<void> _quickSort() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const QuickSortRoute()));
    if (mounted) await _load();
  }

  void _onTrashed(String id) {
    if (mounted) setState(() => _trashedIDs.add(id));
  }

  void _onFavouriteChanged(MediaItemDto changed) {
    if (!mounted) return;
    setState(() {
      _items = [
        for (final item in _items ?? <MediaItemDto>[])
          item.id == changed.id
              ? item.rebuild((b) => b..favourite = changed.favourite)
              : item,
      ];
    });
  }

  void _onRestored(String id) {
    if (!mounted) return;
    setState(() => _trashedIDs.remove(id));
    // The item is missing if the list was loaded while it was in the trash.
    if (!(_items ?? []).any((item) => item.id == id)) _load();
  }

  Future<void> _trashSelected() async {
    final messenger = ScaffoldMessenger.of(context);
    final trashed = await _runForSelected(
      (item) => mediaItemsApi.recycleMediaItem(id: item.id),
      failure: 'Failed moving some items to the trash',
    );
    if (trashed.isEmpty) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          trashed.length == 1
              ? 'Moved 1 item to the trash.'
              : 'Moved ${trashed.length} items to the trash.',
        ),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            var failed = 0;
            for (final item in trashed) {
              try {
                await mediaItemsApi.unRecycleMediaItem(id: item.id);
              } catch (e) {
                debugPrint('Error restoring ${item.id}: $e');
                failed++;
              }
            }
            if (failed > 0) {
              messenger.showSnackBar(
                SnackBar(content: Text('Failed restoring $failed items.')),
              );
            }
            if (mounted) await _load();
          },
        ),
      ),
    );
  }

  Future<void> _setSelectedFavourite(bool favourite) {
    return _runForSelected(
      (item) => favourite
          ? mediaItemsApi.addToFavourites(id: item.id)
          : mediaItemsApi.removeFromFavourites(id: item.id),
      failure: 'Failed changing some favourites',
    );
  }

  Future<void> _addSelectedToCategory({required bool move}) async {
    final target = await pickCategory(
      context,
      title: move
          ? 'Move to category'
          : widget.favourites
          ? 'Add to category'
          : 'Also add to category',
      excludeID: widget.categoryID,
    );
    if (target == null || !mounted) return;

    await _runForSelected((item) async {
      if (!item.categories.any((c) => c.id == target.id)) {
        await mediaItemsApi.addMediaItemToCategory(
          id: item.id,
          addOrRemoveSingleCategoryDto: _categoryBody(target.id),
        );
      }
      if (move && widget.categoryID != null) await _removeFromCategory(item);
    }, failure: 'Failed changing the category of some items');
  }

  Future<void> _removeSelectedFromCategory() {
    return _runForSelected(
      _removeFromCategory,
      failure: 'Failed removing some items',
    );
  }

  Future<void> _removeFromCategory(MediaItemDto item) {
    return mediaItemsApi.removeMediaItemFromCategory(
      id: item.id,
      addOrRemoveSingleCategoryDto: _categoryBody(widget.categoryID!),
    );
  }

  Future<void> _setAsThumbnail() {
    return _runForSelected(
      (item) => categoriesApi.update(
        id: widget.categoryID!,
        patchCategoryDto: PatchCategoryDto((b) => b..thumbnail.replace(item)),
      ),
      failure: 'Failed changing the thumbnail',
    );
  }

  AddOrRemoveSingleCategoryDto _categoryBody(String id) =>
      AddOrRemoveSingleCategoryDto((b) => b..categoryID = id);

  /// Runs an action on each selected item in turn, then reloads the list. Items
  /// that fail stay selected. Returns the ones that succeed.
  Future<List<MediaItemDto>> _runForSelected(
    Future<void> Function(MediaItemDto item) action, {
    required String failure,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final items = _items!
        .where((item) => _selectedIDs.contains(item.id))
        .toList();
    setState(() => _isWorking = true);

    final done = <MediaItemDto>[];
    for (final item in items) {
      try {
        await action(item);
        done.add(item);
      } catch (e) {
        debugPrint('Action failed for ${item.id}: $e');
      }
    }

    messenger.clearSnackBars();
    final failed = items.length - done.length;
    if (failed > 0) {
      messenger.showSnackBar(
        SnackBar(content: Text('$failure ($failed of ${items.length}).')),
      );
    }

    if (mounted) {
      _selectedIDs.removeAll(done.map((item) => item.id));
      await _load();
    }
    if (mounted) setState(() => _isWorking = false);
    return done;
  }
}
