import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/shuffle_settings.dart';
import 'package:isaacs_simple_media_mobile/widgets/new_category_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';

/// Lets the user pick or create a category. Returns null when dismissed.
///
/// [forSearch] offers [uncategorisedID] instead of a new category.
Future<CategoryDto?> pickCategory(
  BuildContext context, {
  required String title,
  String? excludeID,
  bool forSearch = false,
}) {
  return showModalBottomSheet<CategoryDto>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _CategoryPickerSheet(
      title: title,
      excludeID: excludeID,
      forSearch: forSearch,
    ),
  );
}

class _CategoryPickerSheet extends StatefulWidget {
  const _CategoryPickerSheet({
    required this.title,
    this.excludeID,
    required this.forSearch,
  });

  final String title;
  final String? excludeID;
  final bool forSearch;

  @override
  State<_CategoryPickerSheet> createState() => _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends State<_CategoryPickerSheet> {
  List<CategoryDto>? _categories;
  Object? _error;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await CategoriesApi(
        ApiConfig.dio(),
        standardSerializers,
      ).findAll(includeMedia: false);
      if (!mounted) return;
      setState(() {
        _categories =
            (response.data?.toList() ?? [])
                .where((c) => c.id != widget.excludeID)
                .toList()
              ..sort(
                (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
              );
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _createCategory() async {
    final category = await showDialog<CategoryDto>(
      context: context,
      builder: (context) => NewCategoryDialog(initialName: _filter.trim()),
    );
    if (category != null && mounted) Navigator.of(context).pop(category);
  }

  @override
  Widget build(BuildContext context) {
    final filter = _filter.trim().toLowerCase();
    final categories = (_categories ?? [])
        .where((c) => c.name.toLowerCase().contains(filter))
        .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: const InputDecoration(
                labelText: 'Search categories',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _filter = value),
            ),
          ),
          if (widget.forSearch)
            ListTile(
              title: const Text('Uncategorised'),
              onTap: () => Navigator.of(context).pop(
                CategoryDto(
                  (b) => b
                    ..id = uncategorisedID
                    ..name = 'Uncategorised'
                    ..createdAt = DateTime(2000).toUtc()
                    ..updatedAt = DateTime(2000).toUtc(),
                ),
              ),
            )
          else
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('New category'),
              onTap: _createCategory,
            ),
          if (_error != null)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Failed loading categories.'),
            )
          else if (_categories == null)
            const Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: categories.length,
                itemBuilder: (context, index) => ListTile(
                  title: Text(categories[index].name),
                  onTap: () => Navigator.of(context).pop(categories[index]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
