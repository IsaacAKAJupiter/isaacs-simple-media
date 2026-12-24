import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_thumbnail.dart';
import 'package:isaacs_simple_media_mobile/save_media.dart';
import 'package:isaacs_simple_media_mobile/widgets/zoomable_video_player.dart';
import 'package:openapi/openapi.dart';
import 'package:photo_view/photo_view.dart';

/// How many items before the last one to start loading more.
const _loadMoreMargin = 5;

class MediaViewerRoute extends StatefulWidget {
  const MediaViewerRoute({
    super.key,
    required this.mediaItems,
    required this.initialIndex,
    this.ignoreIncrementViews = false,
    this.showCategoryInfo = false,
    this.allowTrash = true,
    this.onTrashed,
    this.onRestored,
    this.onFavouriteChanged,
    this.loadMore,
  });

  final List<MediaItemDto> mediaItems;
  final int initialIndex;
  final bool ignoreIncrementViews;
  final bool showCategoryInfo;
  final bool allowTrash;

  /// Called with the item ID after it has been moved to the trash.
  final void Function(String id)? onTrashed;

  /// Called with the item ID after a move to the trash has been undone. This
  /// can happen after the viewer has closed.
  final void Function(String id)? onRestored;

  /// Called with the changed item after it was added to the favourites or
  /// removed from them.
  final void Function(MediaItemDto item)? onFavouriteChanged;

  /// Called near the end of the list, if there may be more items than
  /// [mediaItems]. Returns all items there are now, old and new.
  final Future<List<MediaItemDto>> Function()? loadMore;

  @override
  State<MediaViewerRoute> createState() => _MediaViewerRouteState();
}

class _MediaViewerRouteState extends State<MediaViewerRoute> {
  late PageController _pageController;
  late int _currentIndex;
  bool _isZoomed = false;
  bool _showUI = true;
  bool _isTrashing = false;
  late final List<MediaItemDto> _mediaItems = List.of(widget.mediaItems);

  /// The items that were ever in the list, including trashed ones.
  late final Set<String> _knownIDs = {
    for (final item in widget.mediaItems) item.id,
  };
  bool _isLoadingMore = false;

  final mediaItemsApi = MediaItemApi(ApiConfig.dio(), standardSerializers);

  void _onScaleChanged(bool isZoomed) {
    setState(() => _isZoomed = isZoomed);
  }

  void _toggleUI() {
    setState(() => _showUI = !_showUI);
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);
    _incrementMediaItemViews(_currentIndex);
    _loadMoreIfNeeded();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The list is only empty while the viewer closes after its last item has
    // been moved to the trash.
    if (_mediaItems.isEmpty) return const ColoredBox(color: Colors.black);

    final currentItem = _mediaItems[_currentIndex];

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: (!widget.showCategoryInfo && _showUI)
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              iconTheme: const IconThemeData(color: Colors.white),
              actions: [
                _buildFavouriteButton(currentItem),
                _buildMoreButton(currentItem),
              ],
            )
          : null,
      body: Stack(
        children: [
          GestureDetector(
            onTap: _toggleUI,
            behavior: HitTestBehavior.opaque,
            child: PageView.builder(
              physics: _isZoomed
                  ? const NeverScrollableScrollPhysics()
                  : const AlwaysScrollableScrollPhysics(),
              controller: _pageController,
              itemCount: _mediaItems.length,
              onPageChanged: (index) {
                setState(() {
                  _currentIndex = index;
                  _isZoomed = false;
                });
                _incrementMediaItemViews(index);
                _loadMoreIfNeeded();
              },
              itemBuilder: (context, index) {
                final item = _mediaItems[index];
                final isVideo = item.mediaType.startsWith('video/');

                if (isVideo) {
                  final hlsUrl =
                      '${ApiConfig.baseUrl}/static/hls/${item.id}/stream.m3u8';
                  return ZoomableVideoPlayer(
                    key: ValueKey('${item.id}_$index'),
                    videoUrl: hlsUrl,
                    shouldPlay: index == _currentIndex,
                    onScaleChanged: _onScaleChanged,
                  );
                } else {
                  final imageUrl =
                      '${ApiConfig.baseUrl}/static/${item.id}.${item.extension_}';
                  return PhotoView(
                    key: ValueKey('${item.id}_$index'),
                    imageProvider: CachedNetworkImageProvider(imageUrl),
                    minScale: PhotoViewComputedScale.contained,
                    maxScale: PhotoViewComputedScale.covered * 2,
                    heroAttributes: PhotoViewHeroAttributes(tag: item.id),
                    scaleStateChangedCallback: (state) {
                      _onScaleChanged(state != PhotoViewScaleState.initial);
                    },
                  );
                }
              },
            ),
          ),

          if (widget.showCategoryInfo)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !_showUI,
                child: AnimatedOpacity(
                  opacity: _showUI ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: _buildCategoryHeader(context, currentItem),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCategoryHeader(BuildContext context, MediaItemDto item) {
    final category = item.categories.firstOrNull;
    final categoryName = category?.name ?? 'Uncategorised';

    final topPadding = MediaQuery.of(context).padding.top;

    return Container(
      padding: EdgeInsets.only(
        top: topPadding + 8,
        bottom: 16,
        left: 16,
        right: 8,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.black.withValues(alpha: 0.85),
            Colors.black.withValues(alpha: 0.4),
            Colors.transparent,
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8.0),
            child: SizedBox(
              width: 44,
              height: 44,
              child: _buildThumbnail(category?.thumbnail),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              categoryName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
                shadows: [Shadow(blurRadius: 3, color: Colors.black54)],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _buildFavouriteButton(item),
          if (widget.allowTrash)
            IconButton(
              tooltip: 'Move to trash',
              icon: const Icon(
                Icons.delete_outline,
                color: Colors.white,
                size: 28,
              ),
              onPressed: _isTrashing ? null : _trashCurrentItem,
            ),
          _buildMoreButton(item),
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close, color: Colors.white, size: 28),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildMoreButton(MediaItemDto item) {
    return PopupMenuButton<void>(
      tooltip: 'More',
      iconColor: Colors.white,
      itemBuilder: (_) => [
        PopupMenuItem(
          onTap: () => saveToDevice(context, item),
          child: const Text('Save to this device'),
        ),
        PopupMenuItem(
          onTap: () => shareMedia(context, item),
          child: const Text('Share'),
        ),
      ],
    );
  }

  Widget _buildFavouriteButton(MediaItemDto item) {
    final isFavourite = item.favourite ?? false;
    return IconButton(
      tooltip: isFavourite ? 'Remove from favourites' : 'Add to favourites',
      icon: Icon(
        isFavourite ? Icons.favorite : Icons.favorite_border,
        color: isFavourite ? Colors.redAccent : Colors.white,
        size: 28,
      ),
      onPressed: () => _setFavourite(item, !isFavourite),
    );
  }

  Widget _buildThumbnail(MediaItemDto? thumbnail) {
    if (thumbnail == null) {
      return Container(
        color: Colors.grey.shade800,
        child: const Center(
          child: Icon(Icons.image_outlined, size: 24, color: Colors.grey),
        ),
      );
    }

    return MediaThumbnail(thumbnail);
  }

  Future<void> _loadMoreIfNeeded() async {
    final loadMore = widget.loadMore;
    if (loadMore == null || _isLoadingMore) return;
    if (_currentIndex < _mediaItems.length - _loadMoreMargin) return;

    _isLoadingMore = true;
    final items = await loadMore();
    _isLoadingMore = false;
    // An empty list means that the viewer is closing.
    if (!mounted || _mediaItems.isEmpty) return;
    setState(() {
      _mediaItems.addAll(items.where((item) => _knownIDs.add(item.id)));
    });
  }

  Future<void> _incrementMediaItemViews(int index) async {
    if (widget.ignoreIncrementViews) return;
    if (index < 0 || index >= _mediaItems.length) return;

    final item = _mediaItems[index];
    try {
      await mediaItemsApi.incrementViews(id: item.id);
    } catch (e) {
      debugPrint('Error incrementing views for ${item.id}: $e');
    }
  }

  Future<void> _setFavourite(MediaItemDto item, bool favourite) async {
    final messenger = ScaffoldMessenger.of(context);

    // Shown right away, and put back if it fails.
    void show(bool value) {
      final index = _mediaItems.indexWhere((i) => i.id == item.id);
      if (!mounted || index < 0) return;
      setState(() {
        _mediaItems[index] = _mediaItems[index].rebuild(
          (b) => b..favourite = value,
        );
      });
    }

    show(favourite);
    try {
      if (favourite) {
        await mediaItemsApi.addToFavourites(id: item.id);
      } else {
        await mediaItemsApi.removeFromFavourites(id: item.id);
      }
    } catch (e) {
      debugPrint('Error changing favourite ${item.id}: $e');
      show(!favourite);
      messenger.showSnackBar(
        const SnackBar(content: Text('Failed changing the favourite.')),
      );
      return;
    }
    widget.onFavouriteChanged?.call(
      item.rebuild((b) => b..favourite = favourite),
    );
  }

  Future<void> _trashCurrentItem() async {
    final item = _mediaItems[_currentIndex];
    final messenger = ScaffoldMessenger.of(context);
    final onRestored = widget.onRestored;

    setState(() => _isTrashing = true);
    try {
      await mediaItemsApi.recycleMediaItem(id: item.id);
    } catch (e) {
      debugPrint('Error moving ${item.id} to trash: $e');
      messenger.showSnackBar(
        const SnackBar(content: Text('Failed moving item to trash.')),
      );
      if (mounted) setState(() => _isTrashing = false);
      return;
    }

    widget.onTrashed?.call(item.id);
    // By ID, as the item may have become a favourite in the meantime.
    final index = _mediaItems.indexWhere((i) => i.id == item.id);
    if (mounted) _removeItemAt(index);

    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Moved to trash.'),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            try {
              await mediaItemsApi.unRecycleMediaItem(id: item.id);
            } catch (e) {
              debugPrint('Error restoring ${item.id}: $e');
              messenger.showSnackBar(
                const SnackBar(content: Text('Failed restoring item.')),
              );
              return;
            }

            onRestored?.call(item.id);
            if (mounted && _mediaItems.isNotEmpty) _insertItem(index, item);
          },
        ),
      ),
    );
  }

  void _removeItemAt(int index) {
    if (_mediaItems.length == 1) {
      setState(_mediaItems.clear);
      Navigator.of(context).pop();
      return;
    }

    final wasCurrent = index == _currentIndex;
    setState(() {
      _mediaItems.removeAt(index);
      if (index < _currentIndex || _currentIndex >= _mediaItems.length) {
        _currentIndex--;
      }
      _isTrashing = false;
      _isZoomed = false;
    });
    _syncPage();
    if (wasCurrent) _incrementMediaItemViews(_currentIndex);
    _loadMoreIfNeeded();
  }

  void _insertItem(int index, MediaItemDto item) {
    setState(() {
      _currentIndex = index.clamp(0, _mediaItems.length);
      _mediaItems.insert(_currentIndex, item);
      _isZoomed = false;
    });
    _syncPage();
  }

  /// Moves the page view to the current index once it has been laid out with the
  /// changed list.
  void _syncPage() {
    final index = _currentIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      if (_pageController.page?.round() != index) {
        _pageController.jumpToPage(index);
      }
    });
  }
}
