import 'package:material_ui/material_ui.dart';
import 'package:isaacs_simple_media_mobile/routes/media_grid.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_thumbnail.dart';
import 'package:openapi/openapi.dart';

class CategoryCard extends StatelessWidget {
  final CategoryDto? category;

  /// Whether this is the card for the favourites, without a [category].
  final bool favourites;

  /// The last played video, if this is the card for unfinished ones.
  final MediaItemDto? watching;

  /// How many unfinished videos there are.
  final num watchingCount;

  /// Called when the user picks Delete from the card's menu. The menu is hidden
  /// without it.
  final VoidCallback? onDelete;

  /// Called when the user picks trash all from the card's menu, which only shows
  /// it if this is set.
  final VoidCallback? onTrashAll;

  /// Called after returning from the category's media, which may have changed.
  final VoidCallback? onReturn;

  const CategoryCard({
    super.key,
    required this.category,
    this.favourites = false,
    this.watching,
    this.watchingCount = 0,
    this.onDelete,
    this.onTrashAll,
    this.onReturn,
  });

  @override
  Widget build(BuildContext context) {
    final name =
        category?.name ??
        (watching != null
            ? 'Continue watching'
            : favourites
            ? 'Favourites'
            : 'Uncategorised');
    final description = watching != null
        ? '$watchingCount unfinished '
              '${watchingCount == 1 ? 'video' : 'videos'}'
        : category?.description?.asString ?? '';
    final tags = category?.tags?.toList() ?? [];

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
      child: InkWell(
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (context) => MediaGridRoute(
                categoryID: category?.id,
                favourites: favourites,
                watching: watching != null,
                title: name,
              ),
            ),
          );
          onReturn?.call();
        },
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                color: Colors.grey.shade800,
                child: _buildThumbnail(watching ?? category?.thumbnail),
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                    begin: Alignment.bottomCenter,
                    end: Alignment.center,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          shadows: [Shadow(blurRadius: 2, color: Colors.black)],
                        ),
                      ),
                      if (description.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            description,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade300,
                              shadows: const [
                                Shadow(blurRadius: 2, color: Colors.black),
                              ],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      if (tags.isNotEmpty)
                        Wrap(
                          spacing: 5.0,
                          children: tags.map((tag) {
                            final rawTagColour = tag.colour.isNotEmpty
                                ? tag.colour
                                : '#000000';
                            final tagColour = Color(
                              int.parse(
                                    rawTagColour.substring(1, 7),
                                    radix: 16,
                                  ) +
                                  0xFF000000,
                            );
                            final isDark = tagColour.computeLuminance() < 0.5;
                            final textColour = isDark
                                ? Colors.white
                                : Colors.black;

                            return Chip(
                              label: Text(
                                tag.name,
                                style: TextStyle(color: textColour),
                              ),
                              backgroundColor: tagColour,
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (onDelete != null)
              Positioned(
                top: 4,
                right: 4,
                child: PopupMenuButton<void>(
                  tooltip: 'Options for $name',
                  icon: const Icon(
                    Icons.more_vert,
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                  ),
                  itemBuilder: (context) => [
                    if (onTrashAll != null)
                      PopupMenuItem(
                        onTap: onTrashAll,
                        child: const Text('Trash all media'),
                      ),
                    PopupMenuItem(
                      onTap: onDelete,
                      child: const Text('Delete category'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildThumbnail(MediaItemDto? thumbnail) {
    if (thumbnail == null) {
      return const Center(
        child: Icon(Icons.image_outlined, size: 48, color: Colors.grey),
      );
    }

    return MediaThumbnail(thumbnail);
  }
}
