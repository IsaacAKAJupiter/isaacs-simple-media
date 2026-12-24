import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';

/// Moves all of a category's media to the trash and keeps the category. Closes
/// with true once that is done.
class TrashAllDialog extends StatefulWidget {
  final CategoryDto category;

  const TrashAllDialog({super.key, required this.category});

  @override
  State<TrashAllDialog> createState() => _TrashAllDialogState();
}

class _TrashAllDialogState extends State<TrashAllDialog> {
  final _categoriesApi = CategoriesApi(ApiConfig.dio(), standardSerializers);

  bool _includeShared = false;
  bool _working = false;
  bool _failed = false;

  Future<void> _trash() async {
    setState(() {
      _working = true;
      _failed = false;
    });

    try {
      await _categoriesApi.recycleCategoryMedia(
        id: widget.category.id,
        includeShared: _includeShared,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('Error trashing media in ${widget.category.id}: $e');
      if (!mounted) return;
      setState(() {
        _working = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.category.mediaItems?.toList() ?? [];
    final shared = items.where((i) => i.categories.length > 1).length;
    final trashing = _includeShared ? items.length : items.length - shared;

    return PopScope(
      canPop: !_working,
      child: AlertDialog(
        scrollable: true,
        title: Text('Trash all media in "${widget.category.name}"?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$trashing ${trashing == 1 ? 'item goes' : 'items go'} to the trash. '
              '${shared > 0 && !_includeShared ? '$shared also in other categories '
                        '${shared == 1 ? 'stays where it is' : 'stay where they are'}. ' : ''}'
              'The category is kept.',
            ),
            if (shared > 0)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text('Also trash $shared in other categories'),
                value: _includeShared,
                onChanged: _working
                    ? null
                    : (value) =>
                          setState(() => _includeShared = value ?? false),
              ),
            if (_failed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Failed moving the media to the trash.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _working ? null : () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: _working || trashing == 0 ? null : _trash,
            child: const Text('Move to trash'),
          ),
        ],
      ),
    );
  }
}
