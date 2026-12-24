import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';

/// Shows similar images side by side, to choose which to keep.
class DuplicateGroupCard extends StatefulWidget {
  const DuplicateGroupCard({
    super.key,
    required this.images,
    required this.onView,
    required this.onTrashOthers,
    required this.onDismiss,
  });

  final List<DuplicateImageDto> images;
  final void Function(int index) onView;

  /// Called with the IDs to keep, and the categories to add those to. Null
  /// while something else is being done.
  final void Function(Set<String> keptIDs, List<CategoryDto> categories)?
  onTrashOthers;
  final VoidCallback? onDismiss;

  @override
  State<DuplicateGroupCard> createState() => _DuplicateGroupCardState();
}

class _DuplicateGroupCardState extends State<DuplicateGroupCard>
    with AutomaticKeepAliveClientMixin {
  /// Remembers what was chosen when scrolled out of view.
  @override
  bool get wantKeepAlive => true;

  /// Nothing is picked for the trash up front, as a match can be wrong.
  late final Set<String> _keptIDs = {for (final i in widget.images) i.item.id};
  bool _addCategories = true;

  /// The categories of the trashed images that a kept image isn't in.
  List<CategoryDto> get _missingCategories {
    final kept = widget.images.where((i) => _keptIDs.contains(i.item.id));
    final categories = <String, CategoryDto>{};
    for (final image in widget.images) {
      if (_keptIDs.contains(image.item.id)) continue;
      for (final category in image.item.categories) {
        if (kept.any((k) => !isInCategory(k.item, category.id))) {
          categories[category.id] = category;
        }
      }
    }
    return categories.values.toList();
  }

  void _toggleKept(String id) {
    setState(() {
      if (!_keptIDs.remove(id)) _keptIDs.add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final enabled = widget.onTrashOthers != null;
    final trashCount = widget.images.length - _keptIDs.length;
    final missing = _keptIDs.isEmpty ? <CategoryDto>[] : _missingCategories;

    return Card(
      margin: const EdgeInsets.all(8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < widget.images.length; i += 2)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Expanded(child: _buildImage(i, enabled)),
                  Expanded(
                    child: i + 1 < widget.images.length
                        ? _buildImage(i + 1, enabled)
                        : const SizedBox(),
                  ),
                ],
              ),
            if (missing.isNotEmpty)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  'Add the kept ${_keptIDs.length == 1 ? 'image' : 'images'} '
                  'to ${missing.map((c) => c.name).join(', ')}',
                ),
                value: _addCategories,
                onChanged: enabled
                    ? (value) => setState(() => _addCategories = value!)
                    : null,
              ),
            if (_keptIDs.isEmpty || trashCount == 0)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  _keptIDs.isEmpty
                      ? 'Choose at least one to keep.'
                      : 'Untick the ones you don\'t want to keep.',
                ),
              ),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: widget.onDismiss,
                  child: const Text('Not duplicates'),
                ),
                FilledButton(
                  onPressed: enabled && trashCount > 0 && _keptIDs.isNotEmpty
                      ? () => widget.onTrashOthers!(
                          Set.of(_keptIDs),
                          _addCategories ? missing : [],
                        )
                      : null,
                  child: Text(
                    trashCount == 0
                        ? 'Move to trash'
                        : 'Move $trashCount to trash',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImage(int index, bool enabled) {
    final image = widget.images[index];
    final item = image.item;
    final kept = _keptIDs.contains(item.id);
    final categories = item.categories.map((c) => c.name).join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          key: ValueKey('view-${item.id}'),
          onTap: () => widget.onView(index),
          child: Container(
            height: 180,
            width: double.infinity,
            color: Colors.black,
            child: Opacity(
              opacity: kept ? 1 : 0.4,
              child: CachedNetworkImage(
                imageUrl:
                    '${ApiConfig.baseUrl}/static/${item.id}.${item.extension_}',
                fit: BoxFit.contain,
                placeholder: (_, _) =>
                    const Center(child: CircularProgressIndicator()),
                errorWidget: (_, _, _) => const Icon(Icons.error),
              ),
            ),
          ),
        ),
        CheckboxListTile(
          key: ValueKey('keep-${item.id}'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Keep'),
          value: kept,
          onChanged: enabled ? (_) => _toggleKept(item.id) : null,
        ),
        Text(item.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
        Text('${image.width} × ${image.height}, ${_formatSize(item.size)}'),
        Text(DateFormat.yMMMd().format(item.createdAt.toLocal())),
        Text(
          categories.isEmpty ? 'Uncategorised' : categories,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

bool isInCategory(MediaItemDto item, String categoryID) =>
    item.categories.any((c) => c.id == categoryID);

String _formatSize(num bytes) => bytes < 1000000
    ? '${(bytes / 1000).ceil()} KB'
    : '${(bytes / 1000000).toStringAsFixed(1)} MB';
