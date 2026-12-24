import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';

/// Asks what to do with a category's media, then deletes the category. Closes
/// with true once it is deleted.
class DeleteCategoryDialog extends StatefulWidget {
  final CategoryDto category;
  final List<CategoryDto> otherCategories;

  const DeleteCategoryDialog({
    super.key,
    required this.category,
    required this.otherCategories,
  });

  @override
  State<DeleteCategoryDialog> createState() => _DeleteCategoryDialogState();
}

class _DeleteCategoryDialogState extends State<DeleteCategoryDialog> {
  final _categoriesApi = CategoriesApi(ApiConfig.dio(), standardSerializers);

  late final List<CategoryDto> _otherCategories = [...widget.otherCategories]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  String _media = 'keep';
  String? _moveTo;
  bool _includeShared = false;
  bool _working = false;
  bool _failed = false;

  bool get _canDelete => !_working && (_media != 'move' || _moveTo != null);

  Future<void> _delete() async {
    setState(() {
      _working = true;
      _failed = false;
    });

    try {
      await _categoriesApi.remove(
        id: widget.category.id,
        media: _media,
        moveTo: _media == 'move' ? _moveTo : null,
        includeShared: _media == 'trash' ? _includeShared : null,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('Error deleting category ${widget.category.id}: $e');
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

    return PopScope(
      canPop: !_working,
      child: AlertDialog(
        scrollable: true,
        title: Text('Delete "${widget.category.name}"?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (items.isEmpty)
              const Text('This category has no media in it.')
            else
              ..._buildOptions(items),
            if (_failed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Failed deleting the category.',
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
            onPressed: _canDelete ? _delete : null,
            child: const Text('Delete category'),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildOptions(List<MediaItemDto> items) {
    final shared = items.where((i) => i.categories.length > 1).length;
    final trashing = _includeShared ? items.length : items.length - shared;

    return [
      Text(
        'What should happen to the ${items.length} '
        '${items.length == 1 ? 'item' : 'items'} in it?',
      ),
      RadioGroup<String>(
        groupValue: _media,
        onChanged: (value) {
          if (!_working && value != null) setState(() => _media = value);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const RadioListTile(
              contentPadding: EdgeInsets.zero,
              value: 'keep',
              title: Text('Keep'),
              subtitle: Text(
                "Items that aren't in another category go to Uncategorised.",
              ),
            ),
            if (_otherCategories.isNotEmpty)
              const RadioListTile(
                contentPadding: EdgeInsets.zero,
                value: 'move',
                title: Text('Move to another category'),
                subtitle: Text(
                  'Every item is added to the category you choose.',
                ),
              ),
            if (_media == 'move')
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _moveTo,
                hint: const Text('Choose a category'),
                items: [
                  for (final other in _otherCategories)
                    DropdownMenuItem(
                      value: other.id,
                      child: Text(other.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _working
                    ? null
                    : (value) => setState(() => _moveTo = value),
              ),
            RadioListTile(
              contentPadding: EdgeInsets.zero,
              value: 'trash',
              title: const Text('Move to trash'),
              subtitle: Text(
                '$trashing ${trashing == 1 ? 'item goes' : 'items go'} to the trash.'
                '${shared > 0 && !_includeShared ? ' $shared also in other categories '
                          '${shared == 1 ? 'stays' : 'stay'} there.' : ''}',
              ),
            ),
            if (_media == 'trash' && shared > 0)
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
          ],
        ),
      ),
    ];
  }
}
