import 'package:material_ui/material_ui.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_thumbnail.dart';
import 'package:openapi/openapi.dart';

class MediaGridItem extends StatefulWidget {
  const MediaGridItem({
    super.key,
    required this.item,
    required this.onTap,
    this.onLongPress,
    this.selected = false,
  });

  final MediaItemDto item;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selected;

  @override
  State<MediaGridItem> createState() => _MediaGridItemState();
}

class _MediaGridItemState extends State<MediaGridItem>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  /// How much of an unfinished video was watched, from 0 to 1.
  double? get _progress {
    final position = widget.item.playbackPosition;
    final duration = widget.item.playbackDuration;
    if (position == null || duration == null || duration <= 0) return null;
    return position / duration;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final isVideo = widget.item.mediaType.startsWith('video/');
    final isGIF = widget.item.mediaType == 'image/gif';

    return GestureDetector(
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: GridTile(
        child: Stack(
          fit: StackFit.expand,
          children: [
            MediaThumbnail(widget.item),
            if (isVideo || isGIF)
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Icon(
                    isVideo ? Icons.videocam_outlined : Icons.gif_outlined,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
            if (_progress case final progress?)
              Positioned(
                left: 4,
                right: 4,
                bottom: 4,
                child: LinearProgressIndicator(
                  value: progress,
                  semanticsLabel: 'Watched',
                  color: Colors.redAccent,
                  backgroundColor: Colors.black.withValues(alpha: 0.6),
                ),
              ),
            if (widget.selected)
              Container(
                color: Colors.black.withValues(alpha: 0.5),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.check_circle,
                  color: Colors.white,
                  size: 40,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
