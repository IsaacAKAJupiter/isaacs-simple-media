import 'dart:async';

import 'package:chewie/chewie.dart';
import 'package:material_ui/material_ui.dart';
import 'package:isaacs_simple_media_mobile/playback.dart';
import 'package:isaacs_simple_media_mobile/widgets/custom_chewie_controls.dart';
import 'package:openapi/openapi.dart';
import 'package:video_player/video_player.dart';

class ZoomableVideoPlayer extends StatefulWidget {
  /// Whose position to go on from and to save, or null to always start at the
  /// beginning.
  final MediaItemDto? item;
  final String videoUrl;
  final bool shouldPlay;
  final bool looping;
  final void Function(bool isZoomed) onScaleChanged;

  /// Called at the end of the video, unless it is [looping].
  final VoidCallback? onEnded;

  /// Called if the video can't be played.
  final VoidCallback? onFailed;

  /// Called with the item after saving how far it was watched.
  final void Function(MediaItemDto item)? onPlaybackChanged;

  const ZoomableVideoPlayer({
    super.key,
    this.item,
    required this.videoUrl,
    required this.shouldPlay,
    this.looping = true,
    required this.onScaleChanged,
    this.onEnded,
    this.onFailed,
    this.onPlaybackChanged,
  });

  @override
  _ZoomableVideoPlayerState createState() => _ZoomableVideoPlayerState();
}

class _ZoomableVideoPlayerState extends State<ZoomableVideoPlayer> {
  late VideoPlayerController _videoPlayerController;
  ChewieController? _chewieController;
  late TransformationController _transformationController;
  bool _displayForwardSeek = false;
  bool _displayBackwardSeek = false;
  Timer? _seekTimer;
  bool _failed = false;
  bool _hasEnded = false;
  late final PlaybackSaver? _playback = switch (widget.item) {
    null => null,
    final item => PlaybackSaver(item.id, onChanged: widget.onPlaybackChanged),
  };

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
    _transformationController.addListener(_onScaleUpdate);
    _initializePlayer();
  }

  void _onScaleUpdate() {
    final double scale = _transformationController.value.getMaxScaleOnAxis();
    widget.onScaleChanged(scale > 1.0);
  }

  Future<void> _initializePlayer() async {
    _videoPlayerController = VideoPlayerController.networkUrl(
      Uri.parse(widget.videoUrl),
    );
    final savedPosition = _playback?.load();
    try {
      await _videoPlayerController.initialize();
      final position = await savedPosition ?? Duration.zero;
      if (!mounted) return;
      if (position > Duration.zero &&
          position < _videoPlayerController.value.duration) {
        await _videoPlayerController.seekTo(position);
      }
    } catch (e) {
      debugPrint('Error opening ${widget.videoUrl}: $e');
      if (!mounted) return;
      setState(() => _failed = true);
      widget.onFailed?.call();
      return;
    }

    if (mounted) {
      _videoPlayerController.addListener(_onVideoChanged);
      setState(() {
        _chewieController = ChewieController(
          videoPlayerController: _videoPlayerController,
          aspectRatio: _videoPlayerController.value.aspectRatio,
          autoPlay: widget.shouldPlay,
          looping: widget.looping,
          showControlsOnInitialize: false,
          allowedScreenSleep: false,
          customControls: const CustomChewieControls(),
        );
      });
    }
  }

  void _onVideoChanged() {
    final value = _videoPlayerController.value;
    _playback?.update(
      position: value.position,
      duration: value.duration,
      isPlaying: value.isPlaying,
      isLooping: value.isLooping,
    );
    if (value.isCompleted && !_hasEnded && !value.isLooping) {
      widget.onEnded?.call();
    }
    _hasEnded = value.isCompleted;
  }

  @override
  void didUpdateWidget(covariant ZoomableVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.looping != oldWidget.looping) {
      _videoPlayerController.setLooping(widget.looping);
    }

    if (widget.shouldPlay != oldWidget.shouldPlay) {
      if (widget.shouldPlay && _chewieController?.isPlaying == false) {
        _chewieController?.play();
      } else if (!widget.shouldPlay && _chewieController?.isPlaying == true) {
        _chewieController?.pause();
      }
    }
  }

  @override
  void dispose() {
    _transformationController.removeListener(_onScaleUpdate);
    _transformationController.dispose();
    _videoPlayerController.removeListener(_onVideoChanged);
    _playback?.stop();
    _videoPlayerController.dispose();
    _chewieController?.dispose();
    _seekTimer?.cancel();
    super.dispose();
  }

  void _seekRelative(int seconds) {
    if (_chewieController == null) return;
    final newPosition =
        _videoPlayerController.value.position + Duration(seconds: seconds);
    _videoPlayerController.seekTo(newPosition);
    _showSeekIndicator(seconds > 0);
  }

  void _showSeekIndicator(bool isForward) {
    setState(() {
      if (isForward) {
        _displayForwardSeek = true;
        _displayBackwardSeek = false;
      } else {
        _displayBackwardSeek = true;
        _displayForwardSeek = false;
      }
    });

    _seekTimer?.cancel();
    _seekTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) {
        setState(() {
          _displayForwardSeek = false;
          _displayBackwardSeek = false;
        });
      }
    });
  }

  Widget _buildSeekIndicator(bool isForward) {
    final isVisible = isForward ? _displayForwardSeek : _displayBackwardSeek;
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: isVisible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 200),
        child: Align(
          alignment: isForward ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: MediaQuery.of(context).size.width / 4,
            height: double.infinity,
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.horizontal(
                left: isForward ? const Radius.circular(100) : Radius.zero,
                right: isForward ? Radius.zero : const Radius.circular(100),
              ),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isForward ? Icons.fast_forward : Icons.fast_rewind,
                    color: Colors.white,
                    size: 32,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isForward ? '+5s' : '-5s',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const Center(
        child: Text(
          'This video could not be played.',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    return Center(
      child:
          _chewieController != null &&
              _chewieController!.videoPlayerController.value.isInitialized
          ? Stack(
              children: [
                InteractiveViewer(
                  transformationController: _transformationController,
                  panEnabled: true,
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: Chewie(controller: _chewieController!),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onDoubleTapDown: (details) {
                    final width = MediaQuery.of(context).size.width;
                    final isForward = details.globalPosition.dx > width / 2;
                    _seekRelative(isForward ? 5 : -5);
                  },
                  onDoubleTap: () {},
                ),
                _buildSeekIndicator(false),
                _buildSeekIndicator(true),
              ],
            )
          : const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 20),
                Text('Initializing Video...'),
              ],
            ),
    );
  }
}
