import 'package:flutter/foundation.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:openapi/openapi.dart';

/// Stands for unfinished videos where the API takes a category ID.
const continueWatchingID = 'continue-watching';

/// How often to save the position while a video plays.
const _saveInterval = Duration(seconds: 10);

/// The API doesn't remember shorter videos, so they aren't worth a request.
const _minDuration = Duration(minutes: 2);

/// Saves how far a video gets, so that any device can go on from there.
class PlaybackSaver {
  PlaybackSaver(this._itemID, {this.onChanged});

  final String _itemID;

  /// Called with the item after its position was saved, which can be after the
  /// video has closed.
  final void Function(MediaItemDto item)? onChanged;

  final _api = MediaItemApi(ApiConfig.dio(), standardSerializers);

  /// Finishes once everything has been saved, also for other videos.
  static Future<void> get settled => _saving ?? Future.value();
  static Future<void>? _saving;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _savedPosition = Duration.zero;
  bool _wasPlaying = false;

  /// Set when the video starts over, after which it counts as finished.
  bool _finished = false;
  final _sinceSaved = Stopwatch()..start();

  /// Returns where the video was left, or zero.
  Future<Duration> load() async {
    // It may have been closed just now.
    await settled;
    try {
      final response = await _api.getMediaItem(id: _itemID);
      final seconds = response.data?.playbackPosition ?? 0;
      _savedPosition = Duration(milliseconds: (seconds * 1000).round());
    } catch (e) {
      debugPrint('Error loading the position of $_itemID: $e');
    }
    return _position = _savedPosition;
  }

  /// To be called often while the video plays, and when it pauses.
  void update({
    required Duration position,
    required Duration duration,
    required bool isPlaying,
    required bool isLooping,
  }) {
    if (_finished) return;
    const margin = Duration(seconds: 2);
    _duration = duration;
    if (isLooping && _position > duration - margin && position < margin) {
      _position = duration;
      _save();
      _finished = true;
      return;
    }

    _position = position;
    final paused = _wasPlaying && !isPlaying;
    _wasPlaying = isPlaying;
    if (paused || _sinceSaved.elapsed >= _saveInterval) _save();
  }

  /// Saves the position a last time.
  void stop() {
    if (!_finished) _save();
    _finished = true;
  }

  void _save() {
    if (_duration < _minDuration) return;
    if ((_position - _savedPosition).abs() < const Duration(seconds: 1)) return;

    _savedPosition = _position;
    _sinceSaved.reset();
    final playback = PlaybackDto(
      (b) => b
        ..position = _position.inMilliseconds / 1000
        ..duration = _duration.inMilliseconds / 1000,
    );
    final before = _saving;
    late final Future<void> saving;
    saving = Future(() async {
      await before;
      try {
        final response = await _api.savePlayback(
          id: _itemID,
          playbackDto: playback,
        );
        onChanged?.call(response.data!);
      } catch (e) {
        debugPrint('Error saving the position of $_itemID: $e');
      }
      if (_saving == saving) _saving = null;
    });
    _saving = saving;
  }
}
