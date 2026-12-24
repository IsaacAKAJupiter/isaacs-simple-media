import 'package:isaacs_simple_media_mobile/shuffle_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';

enum _Choice { include, exclude }

/// Lets the user change the shuffle settings. Closes with the new settings, or
/// null when dismissed.
class ShuffleSettingsSheet extends StatefulWidget {
  const ShuffleSettingsSheet({
    super.key,
    required this.settings,
    required this.categories,
    required this.tags,
  });

  final ShuffleSettings settings;
  final List<CategoryDto> categories;
  final List<CategoryTagDto> tags;

  @override
  State<ShuffleSettingsSheet> createState() => _ShuffleSettingsSheetState();
}

class _ShuffleSettingsSheetState extends State<ShuffleSettingsSheet> {
  static const _media = {
    null: 'Images and videos',
    'images': 'Images only',
    'videos': 'Videos only',
  };

  late final Map<String, String> _categories = {
    uncategorisedID: 'Uncategorised',
    for (final category in [
      ...widget.categories,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())))
      category.id: category.name,
  };
  late final Map<num, String> _tags = {
    for (final tag in widget.tags) tag.id: tag.name,
  };

  late String _order;
  late String? _mediaType;
  late bool _favourites;
  late Map<String, _Choice> _categoryChoices;
  late Map<num, _Choice> _tagChoices;

  @override
  void initState() {
    super.initState();
    _show(widget.settings);
  }

  void _show(ShuffleSettings settings) {
    _order = settings.order;
    _mediaType = settings.media;
    _favourites = settings.favourites;
    _categoryChoices = {
      for (final id in settings.includeCategories) id: _Choice.include,
      for (final id in settings.excludeCategories) id: _Choice.exclude,
    };
    _tagChoices = {
      for (final id in settings.includeTags) id: _Choice.include,
      for (final id in settings.excludeTags) id: _Choice.exclude,
    };
  }

  void _save() {
    // Only keeps choices that are on screen, which drops deleted categories.
    List<T> pick<T>(
      Map<T, String> options,
      Map<T, _Choice> choices,
      _Choice c,
    ) {
      return options.keys.where((id) => choices[id] == c).toList();
    }

    Navigator.of(context).pop(
      ShuffleSettings(
        order: _order,
        media: _mediaType,
        favourites: _favourites,
        includeCategories: pick(_categories, _categoryChoices, _Choice.include),
        excludeCategories: pick(_categories, _categoryChoices, _Choice.exclude),
        includeTags: pick(_tags, _tagChoices, _Choice.include),
        excludeTags: pick(_tags, _tagChoices, _Choice.exclude),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Order', style: titleStyle),
                  _buildSingleChoice(
                    shuffleOrders,
                    _order,
                    (value) => _order = value,
                  ),
                  const SizedBox(height: 12),
                  Text('Media', style: titleStyle),
                  _buildSingleChoice(
                    _media,
                    _mediaType,
                    (value) => _mediaType = value,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Favourites only'),
                    value: _favourites,
                    onChanged: (value) => setState(() => _favourites = value),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Tap once to include, twice to leave out. With nothing '
                    "included, everything that isn't left out is shuffled.",
                  ),
                  if (_tags.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Tags', style: titleStyle),
                    _buildFilters(_tags, _tagChoices),
                  ],
                  const SizedBox(height: 12),
                  Text('Categories', style: titleStyle),
                  _buildFilters(_categories, _categoryChoices),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                TextButton(
                  onPressed: () =>
                      setState(() => _show(const ShuffleSettings())),
                  child: const Text('Reset'),
                ),
                const Spacer(),
                FilledButton(onPressed: _save, child: const Text('Save')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSingleChoice<T>(
    Map<T, String> options,
    T selected,
    void Function(T value) onSelected,
  ) {
    return Wrap(
      spacing: 8,
      children: [
        for (final MapEntry(:key, :value) in options.entries)
          ChoiceChip(
            label: Text(value),
            selected: key == selected,
            onSelected: (_) => setState(() => onSelected(key)),
          ),
      ],
    );
  }

  Widget _buildFilters<T>(Map<T, String> options, Map<T, _Choice> choices) {
    return Wrap(
      spacing: 8,
      children: [
        for (final MapEntry(key: id, value: name) in options.entries)
          _buildFilter(name, choices[id], () {
            setState(() {
              switch (choices[id]) {
                case null:
                  choices[id] = _Choice.include;
                case _Choice.include:
                  choices[id] = _Choice.exclude;
                case _Choice.exclude:
                  choices.remove(id);
              }
            });
          }),
      ],
    );
  }

  Widget _buildFilter(String name, _Choice? choice, VoidCallback onPressed) {
    final (colour, icon, hint) = switch (choice) {
      _Choice.include => (Colors.green.shade800, Icons.add, 'included'),
      _Choice.exclude => (Colors.red.shade900, Icons.remove, 'left out'),
      null => (null, null, null),
    };

    return ActionChip(
      avatar: icon == null ? null : Icon(icon, color: Colors.white),
      label: Text(
        name,
        semanticsLabel: hint == null ? name : '$name, $hint',
        style: colour == null ? null : const TextStyle(color: Colors.white),
      ),
      backgroundColor: colour,
      onPressed: onPressed,
    );
  }
}
