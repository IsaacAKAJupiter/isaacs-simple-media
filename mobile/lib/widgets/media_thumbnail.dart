import 'package:cached_network_image/cached_network_image.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';

/// A still, small version of an item. Shows the original of an image that has no
/// thumbnail, or whose thumbnail can't be loaded.
class MediaThumbnail extends StatelessWidget {
  const MediaThumbnail(this.item, {super.key, this.fit = BoxFit.cover});

  final MediaItemDto item;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final baseUrl = '${ApiConfig.baseUrl}/static';
    final original = '$baseUrl/${item.id}.${item.extension_}';
    if (item.mediaType.startsWith('video/')) {
      return _image('$baseUrl/thumbnails/${item.id}.png');
    }
    if (item.mediaType == 'image/gif') {
      return _image('$baseUrl/thumbnails/${item.id}.png', fallback: original);
    }

    final path = item.thumbnailPath?.asString;
    return path == null
        ? _image(original)
        : _image('$baseUrl/$path', fallback: original);
  }

  Widget _image(String url, {String? fallback}) {
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      placeholder: (context, url) =>
          const Center(child: CircularProgressIndicator()),
      errorWidget: (context, url, error) => fallback == null
          ? const Icon(Icons.error, color: Colors.redAccent)
          : _image(fallback),
    );
  }
}
