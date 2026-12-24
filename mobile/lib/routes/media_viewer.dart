import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/routes/media_grid.dart';
import 'package:isaacs_simple_media_mobile/shuffle_settings.dart';
import 'package:isaacs_simple_media_mobile/slideshow_seconds.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_thumbnail.dart';
import 'package:isaacs_simple_media_mobile/save_media.dart';
import 'package:isaacs_simple_media_mobile/widgets/zoomable_video_player.dart';
import 'package:openapi/openapi.dart';
import 'package:photo_view/photo_view.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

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
    this.onPlaybackChanged,
    this.currentCategoryID,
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

  /// Called with the changed item after saving how far a video was watched. This
  /// can happen after the viewer has closed.
  final void Function(MediaItemDto item)? onPlaybackChanged;

  /// The category that the viewer was opened from, or [uncategorisedID]. Its
  /// name closes the viewer instead of opening the category another time.
  final String? currentCategoryID;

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

  /// The videos that can't be played.
  final Set<String> _failedIDs = {};

  bool _isPlaying = false;
  int _seconds = 5;
  Timer? _slideTimer;

  /// Goes up whenever the current item is timed again, which ends older waits.
  int _slideTurn = 0;

  /// The item that the slideshow is moving to, which adds no view.
  int? _slideTarget;
  late final AppLifecycleListener _lifecycleListener;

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
    _lifecycleListener = AppLifecycleListener(onHide: () => _setPlaying(false));
    _loadSeconds();
  }

  Future<void> _loadSeconds() async {
    final seconds = await loadSlideshowSeconds();
    if (mounted) setState(() => _seconds = seconds);
  }

  @override
  void dispose() {
    _slideTimer?.cancel();
    if (_isPlaying) _keepScreenOn(false);
    _lifecycleListener.dispose();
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
                _buildPlayButton(),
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
                if (index != _slideTarget) _incrementMediaItemViews(index);
                _slideTarget = null;
                _loadMoreIfNeeded();
                _timeCurrentItem();
              },
              itemBuilder: (context, index) {
                final item = _mediaItems[index];
                final isVideo = item.mediaType.startsWith('video/');

                if (isVideo) {
                  final hlsUrl =
                      '${ApiConfig.baseUrl}/static/hls/${item.id}/stream.m3u8';
                  return ZoomableVideoPlayer(
                    key: ValueKey('${item.id}_$index'),
                    item: item,
                    videoUrl: hlsUrl,
                    shouldPlay: index == _currentIndex,
                    looping: !_isPlaying,
                    onScaleChanged: _onScaleChanged,
                    onEnded: () {
                      if (_isPlaying && index == _currentIndex) _advance();
                    },
                    onFailed: () {
                      _failedIDs.add(item.id);
                      if (index == _currentIndex) _timeCurrentItem();
                    },
                    onPlaybackChanged: widget.onPlaybackChanged,
                  );
                } else {
                  return PhotoView(
                    key: ValueKey('${item.id}_$index'),
                    imageProvider: _imageOf(item),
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
    final topPadding = MediaQuery.of(context).padding.top;

    return Container(
      padding: EdgeInsets.only(
        top: topPadding + 8,
        bottom: 16,
        left: 8,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                onPressed: () => Navigator.of(context).pop(),
              ),
              const Spacer(),
              _buildFavouriteButton(item),
              _buildPlayButton(),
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
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final category in item.categories)
                  _buildCategoryLink(
                    category.id,
                    category.name,
                    category.thumbnail,
                  ),
                if (item.categories.isEmpty)
                  _buildCategoryLink(uncategorisedID, 'Uncategorised', null),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryLink(String id, String name, MediaItemDto? thumbnail) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _openCategory(id, name),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(
                  dimension: 44,
                  child: _buildThumbnail(thumbnail),
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.6,
                ),
                child: Text(
                  name,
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
            ],
          ),
        ),
      ),
    );
  }

  /// Leaves the viewer for a category, or for what is [uncategorisedID].
  void _openCategory(String id, String name) {
    final navigator = Navigator.of(context);
    if (id == widget.currentCategoryID) {
      navigator.pop();
      return;
    }
    navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => MediaGridRoute(
          categoryID: id == uncategorisedID ? null : id,
          title: name,
        ),
      ),
    );
  }

  Widget _buildPlayButton() {
    if (_mediaItems.length < 2) return const SizedBox.shrink();
    return IconButton(
      tooltip: _isPlaying ? 'Pause slideshow' : 'Play slideshow',
      icon: Icon(
        _isPlaying ? Icons.pause : Icons.play_arrow,
        color: Colors.white,
        size: 28,
      ),
      onPressed: () {
        _setPlaying(!_isPlaying);
        if (_isPlaying) setState(() => _showUI = false);
      },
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
        if (_mediaItems.length > 1)
          PopupMenuItem(
            onTap: _chooseSeconds,
            child: Text('Slideshow time: $_seconds seconds'),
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

  ImageProvider _imageOf(MediaItemDto item) => CachedNetworkImageProvider(
    '${ApiConfig.baseUrl}/static/${item.id}.${item.extension_}',
  );

  void _setPlaying(bool playing) {
    if (!mounted || playing == _isPlaying) return;
    setState(() => _isPlaying = playing);
    _keepScreenOn(playing);
    _timeCurrentItem();
  }

  Future<void> _keepScreenOn(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      debugPrint('Error keeping the screen on: $e');
    }
  }

  Future<void> _chooseSeconds() async {
    final seconds = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Time per picture'),
        children: [
          for (final option in slideshowSeconds)
            ListTile(
              title: Text('$option seconds'),
              trailing: option == _seconds ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop(option),
            ),
        ],
      ),
    );
    if (seconds == null || !mounted) return;
    setState(() => _seconds = seconds);
    _timeCurrentItem();
    await saveSlideshowSeconds(seconds);
  }

  /// Lets the slideshow move on from a picture some time after it has loaded.
  /// Videos do that at their end, unless they can't be played.
  Future<void> _timeCurrentItem() async {
    _slideTimer?.cancel();
    final turn = ++_slideTurn;
    if (!_isPlaying || _mediaItems.length < 2) return;

    final item = _mediaItems[_currentIndex];
    if (item.mediaType.startsWith('video/')) {
      if (!_failedIDs.contains(item.id)) return;
    } else {
      await precacheImage(_imageOf(item), context, onError: (_, _) {});
      if (!mounted || turn != _slideTurn) return;
    }

    _slideTimer = Timer(Duration(seconds: _seconds), () {
      // Someone is taking a closer look.
      _isZoomed ? _timeCurrentItem() : _advance();
    });

    final next = _mediaItems[(_currentIndex + 1) % _mediaItems.length];
    if (!next.mediaType.startsWith('video/')) {
      await precacheImage(_imageOf(next), context, onError: (_, _) {});
    }
  }

  /// Moves the slideshow on, back to the start after the last item. Adds no
  /// views.
  void _advance() {
    if (!mounted || !_pageController.hasClients) return;
    final next = (_currentIndex + 1) % _mediaItems.length;
    if (next == _currentIndex) return;
    _slideTarget = next;
    if (next == 0) {
      _pageController.jumpToPage(next);
    } else {
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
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
    if (wasCurrent) {
      _incrementMediaItemViews(_currentIndex);
      _timeCurrentItem();
    }
    _loadMoreIfNeeded();
  }

  void _insertItem(int index, MediaItemDto item) {
    setState(() {
      _currentIndex = index.clamp(0, _mediaItems.length);
      _mediaItems.insert(_currentIndex, item);
      _isZoomed = false;
    });
    _syncPage();
    _timeCurrentItem();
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
