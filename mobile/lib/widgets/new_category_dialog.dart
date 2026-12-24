import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';

/// Asks for a name and creates a category. Closes with the new category.
class NewCategoryDialog extends StatefulWidget {
  const NewCategoryDialog({super.key, this.initialName = ''});

  final String initialName;

  @override
  State<NewCategoryDialog> createState() => _NewCategoryDialogState();
}

class _NewCategoryDialogState extends State<NewCategoryDialog> {
  late final _name = TextEditingController(text: widget.initialName);
  bool _working = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty || _working) return;

    setState(() {
      _working = true;
      _failed = false;
    });
    try {
      final response = await CategoriesApi(
        ApiConfig.dio(),
        standardSerializers,
      ).create(createCategoryDto: CreateCategoryDto((b) => b..name = name));
      if (mounted) Navigator.of(context).pop(response.data);
    } catch (e) {
      debugPrint('Error creating category: $e');
      if (!mounted) return;
      setState(() {
        _working = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_working,
      child: AlertDialog(
        title: const Text('New category'),
        content: TextField(
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Name',
            errorText: _failed ? 'Failed creating the category.' : null,
          ),
          onSubmitted: (_) => _create(),
        ),
        actions: [
          TextButton(
            onPressed: _working ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: _working ? null : _create,
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }
}
