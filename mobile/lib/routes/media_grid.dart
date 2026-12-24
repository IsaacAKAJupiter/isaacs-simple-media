import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/media_filters.dart';
import 'package:isaacs_simple_media_mobile/media_sort.dart';
import 'package:isaacs_simple_media_mobile/playback.dart';
import 'package:isaacs_simple_media_mobile/routes/media_viewer.dart';
import 'package:isaacs_simple_media_mobile/routes/quick_sort.dart';
import 'package:isaacs_simple_media_mobile/routes/upload.dart';
import 'package:isaacs_simple_media_mobile/show_shuffle.dart';
import 'package:isaacs_simple_media_mobile/shuffle_settings.dart';
import 'package:isaacs_simple_media_mobile/upload_files.dart';
import 'package:isaacs_simple_media_mobile/widgets/category_picker_sheet.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_filter_bar.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_grid_item.dart';
import 'package:openapi/openapi.dart';

const _pageSize = 60;

/// The most items that the API returns at once.
const _maxPageSize = 500;

/// How many items before the last one to start loading more.
const _loadMoreMargin = 20;

/// How long to wait for more typing before searching.
const _typingDelay = Duration(milliseconds: 300);

class MediaGridRoute extends StatefulWidget {
  const MediaGridRoute({
    super.key,
    this.categoryID,
    this.favourites = false,
    this.watching = false,
    this.searching = false,
    required this.title,
  });

  final String? categoryID;

  /// Whether to show the favourites instead of a category.
  final bool favourites;

  /// Whether to show the unfinished videos instead of a category.
  final bool watching;

  /// Whether to let the user search all media instead of showing a category.
  final bool searching;
  final String title;

  @override
  State<MediaGridRoute> createState() => _MediaGridRouteState();
}

class _MediaGridRouteState extends State<MediaGridRoute> {
  /// Whether this shows media from any category.
  bool get _isCollection =>
      widget.favourites || widget.watching || widget.searching;

  /// Only used for searching.
  MediaFilters _filters = const MediaFilters();
  final _searchController = TextEditingController();
  Timer? _typingTimer;

  /// The items loaded so far.
  List<MediaItemDto>? _items;

  /// Where the next page starts, or null if everything is loaded.
  String? _nextCursor;
  Future<void>? _loadingMore;
  bool _loadMoreFailed = false;

  /// Goes up with each load, so that the result of an older one is ignored.
  int _loadID = 0;

  /// One of the keys of [mediaSorts], or null until it is read.
  String? _sort;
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

  @override
  void dispose() {
    _typingTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// Loads the list again, with as many items as before to keep the scroll
  /// position.
  Future<void> _load() async {
    final loadID = ++_loadID;
    try {
      _sort ??= await loadMediaSort();
      final wanted = _items?.length ?? 0;
      final items = <String, MediaItemDto>{};
      String? cursor;
      do {
        final page = await _fetchPage(
          cursor,
          max(_pageSize, wanted - items.length),
        );
        for (final item in page.items) {
          items[item.id] = item;
        }
        cursor = page.nextCursor;
      } while (cursor != null && items.length < wanted);

      if (!mounted || loadID != _loadID) return;
      setState(() {
        _items = items.values.toList();
        _nextCursor = cursor;
        _loadMoreFailed = false;
        _error = null;
        _trashedIDs.clear();
        _selectedIDs.retainAll(items.keys);
      });
    } catch (e) {
      debugPrint('Error loading media: $e');
      if (mounted && loadID == _loadID) setState(() => _error = e);
    }
  }

  Future<MediaPageDto> _fetchPage(String? cursor, int limit) async {
    final response = await mediaItemsApi.mediaItemsPage(
      category: widget.favourites
          ? 'favourites'
          : widget.watching
          ? continueWatchingID
          : widget.searching
          ? _filters.category?.id ?? 'all'
          : widget.categoryID ?? uncategorisedID,
      sort: _sort,
      cursor: cursor,
      limit: min(limit, _maxPageSize),
      search: _filters.search.isEmpty ? null : _filters.search,
      media: _filters.media,
      favourites: _filters.favourites ? true : null,
      from: _filters.from,
      to: _filters.to,
    );
    return response.data!;
  }

  /// Adds the next page to the list, if there is one. Sets [_loadMoreFailed]
  /// instead of throwing.
  Future<void> _loadMore({int limit = _pageSize}) async {
    final cursor = _nextCursor;
    if (cursor == null) return;
    await (_loadingMore ??= _loadNextPage(cursor, limit));
  }

  Future<void> _loadNextPage(String cursor, int limit) async {
    try {
      final page = await _fetchPage(cursor, limit);
      // The list may have been loaded again in the meantime.
      if (!mounted || cursor != _nextCursor) return;
      final loadedIDs = {for (final item in _items!) item.id};
      setState(() {
        _items = [
          ..._items!,
          ...page.items.where((item) => !loadedIDs.contains(item.id)),
        ];
        _nextCursor = page.nextCursor;
        _loadMoreFailed = false;
      });
    } catch (e) {
      debugPrint('Error loading more media: $e');
      if (mounted) setState(() => _loadMoreFailed = true);
    } finally {
      _loadingMore = null;
    }
  }

  /// For use while building. Doesn't try again by itself after a failure.
  void _loadMoreAfterBuild() {
    if (_nextCursor == null || _loadingMore != null || _loadMoreFailed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_loadMoreFailed) _loadMore();
    });
  }

  List<MediaItemDto> get _visibleItems => (_items ?? [])
      .where((item) => !_trashedIDs.contains(item.id))
      .where((item) => !widget.favourites || (item.favourite ?? false))
      .where((item) => !widget.watching || item.playbackPosition != null)
      .toList();

  @override
  Widget build(BuildContext context) {
    final items = _visibleItems;
    final hasSelection = _selectedIDs.isNotEmpty;

    return PopScope(
      canPop: !hasSelection && !_isWorking,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isWorking) setState(_selectedIDs.clear);
      },
      child: Scaffold(
        appBar: AppBar(
          title: widget.searching && !hasSelection
              ? _buildSearchField()
              : Text(
                  hasSelection
                      ? '${_selectedIDs.length} selected'
                      : widget.title,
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
              ? _buildSelectionActions()
              : [
                  if (widget.categoryID == null &&
                      !_isCollection &&
                      items.isNotEmpty)
                    TextButton(
                      onPressed: _quickSort,
                      child: const Text('Quick sort'),
                    ),
                  if (!_isCollection)
                    IconButton(
                      tooltip: 'Upload',
                      icon: const Icon(Icons.upload),
                      onPressed: _upload,
                    ),
                  if (!widget.watching && !widget.searching)
                    IconButton(
                      tooltip: 'Shuffle',
                      icon: const Icon(Icons.shuffle),
                      onPressed: _shuffle,
                    ),
                  // Unfinished videos are always sorted by when they were played.
                  if (!widget.watching)
                    PopupMenuButton<String>(
                      tooltip: 'Sort',
                      icon: const Icon(Icons.sort),
                      onSelected: _changeSort,
                      itemBuilder: (context) => [
                        for (final MapEntry(:key, :value) in mediaSorts.entries)
                          CheckedPopupMenuItem(
                            value: key,
                            checked: key == _sort,
                            child: Text(value),
                          ),
                      ],
                    ),
                ],
          bottom: _isWorking
              ? const PreferredSize(
                  preferredSize: Size.fromHeight(4),
                  child: LinearProgressIndicator(),
                )
              : null,
        ),
        body: widget.searching
            ? Column(
                children: [
                  if (!hasSelection)
                    MediaFilterBar(filters: _filters, onChanged: _search),
                  Expanded(child: _buildBody(items)),
                ],
              )
            : _buildBody(items),
      ),
    );
  }

  List<Widget> _buildSelectionActions() {
    final inCategory = widget.categoryID != null;

    return [
      IconButton(
        tooltip: 'Select all',
        icon: const Icon(Icons.select_all),
        onPressed: _isWorking ? null : _selectAll,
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
          if (widget.watching)
            PopupMenuItem(
              onTap: _forgetSelectedPlayback,
              child: const Text('Remove from continue watching'),
            ),
          PopupMenuItem(
            onTap: () => _setSelectedFavourite(!widget.favourites),
            child: Text(
              widget.favourites
                  ? 'Remove from favourites'
                  : 'Add to favourites',
            ),
          ),
          PopupMenuItem(
            onTap: () => _addSelectedToCategory(move: !_isCollection),
            child: Text(_isCollection ? 'Add to category' : 'Move to category'),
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
      // Everything loaded so far may have been trashed, or lost its heart.
      _loadMoreAfterBuild();
      return Center(
        child: _nextCursor == null
            ? Text(
                widget.watching
                    ? 'No unfinished videos.'
                    : widget.searching
                    ? 'Nothing found.'
                    : 'No media items found.',
              )
            : _buildLoadingMore(),
      );
    }

    return CustomScrollView(
      slivers: [
        SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            if (index >= items.length - _loadMoreMargin) _loadMoreAfterBuild();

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
        ),
        // A list only builds the spinner once it is near the screen.
        SliverList.builder(
          itemCount: _nextCursor == null ? 0 : 1,
          itemBuilder: (context, _) => Padding(
            padding: const EdgeInsets.all(16),
            child: Center(child: _buildLoadingMore()),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingMore() {
    if (!_loadMoreFailed) return const CircularProgressIndicator();
    return TextButton(
      onPressed: () {
        setState(() => _loadMoreFailed = false);
        _loadMore();
      },
      child: const Text('Failed loading more. Try again'),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      // Not again after a selection, which hides this for a while.
      autofocus: _loadID <= 1,
      textInputAction: TextInputAction.search,
      textAlignVertical: TextAlignVertical.center,
      decoration: InputDecoration(
        hintText: 'Search file names',
        border: InputBorder.none,
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.close),
                onPressed: () {
                  _searchController.clear();
                  _search(_filters.copyWith(search: ''));
                },
              ),
      ),
      onChanged: (_) {
        // Shows or hides the button.
        setState(() {});
        _typingTimer?.cancel();
        _typingTimer = Timer(_typingDelay, _searchText);
      },
      onSubmitted: (_) => _searchText(),
    );
  }

  void _searchText() {
    final search = _searchController.text.trim();
    if (mounted && search != _filters.search) {
      _search(_filters.copyWith(search: search));
    }
  }

  void _search(MediaFilters filters) {
    _typingTimer?.cancel();
    setState(() {
      _filters = filters.copyWith(search: _searchController.text.trim());
      _items = null;
      _nextCursor = null;
      _error = null;
    });
    _load();
  }

  Future<void> _changeSort(String sort) async {
    if (sort == _sort) return;
    setState(() {
      _sort = sort;
      _items = null;
      _nextCursor = null;
      _error = null;
    });
    await saveMediaSort(sort);
    await _load();
  }

  /// Selects everything in the category, which has to be loaded first. Selects
  /// nothing more if that fails, as it would look like everything was selected.
  Future<void> _selectAll() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _isWorking = true;
      _loadMoreFailed = false;
    });
    while (mounted && _nextCursor != null && !_loadMoreFailed) {
      await _loadMore(limit: _maxPageSize);
    }
    if (!mounted) return;

    setState(() {
      _isWorking = false;
      if (!_loadMoreFailed) {
        _selectedIDs.addAll(_visibleItems.map((item) => item.id));
      }
    });
    if (_loadMoreFailed) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Failed loading everything to select.')),
      );
    }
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
          onPlaybackChanged: _onPlaybackChanged,
          currentCategoryID: _isCollection
              ? null
              : widget.categoryID ?? uncategorisedID,
          loadMore: () async {
            await _loadMore();
            return _visibleItems;
          },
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
      onPlaybackChanged: _onPlaybackChanged,
      currentCategoryID: _isCollection
          ? null
          : widget.categoryID ?? uncategorisedID,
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

  void _onFavouriteChanged(MediaItemDto changed) =>
      _updateItem(changed.id, (b) => b.favourite = changed.favourite);

  void _onPlaybackChanged(MediaItemDto changed) => _updateItem(
    changed.id,
    (b) => b
      ..playbackPosition = changed.playbackPosition
      ..playbackDuration = changed.playbackDuration,
  );

  void _updateItem(String id, void Function(MediaItemDtoBuilder b) update) {
    if (!mounted) return;
    setState(() {
      _items = [
        for (final item in _items ?? <MediaItemDto>[])
          item.id == id ? item.rebuild(update) : item,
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

  Future<void> _forgetSelectedPlayback() {
    return _runForSelected(
      (item) => mediaItemsApi.clearPlayback(id: item.id),
      failure: 'Failed removing some items',
    );
  }

  Future<void> _addSelectedToCategory({required bool move}) async {
    final target = await pickCategory(
      context,
      title: move
          ? 'Move to category'
          : _isCollection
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
