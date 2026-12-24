import 'package:isaacs_simple_media_mobile/media_filters.dart';
import 'package:isaacs_simple_media_mobile/widgets/category_picker_sheet.dart';
import 'package:material_ui/material_ui.dart';

/// The filters of a search other than its text, in a row that scrolls.
class MediaFilterBar extends StatelessWidget {
  const MediaFilterBar({
    super.key,
    required this.filters,
    required this.onChanged,
  });

  final MediaFilters filters;
  final void Function(MediaFilters filters) onChanged;

  @override
  Widget build(BuildContext context) {
    final category = filters.category;
    final added = filters.added;
    final dates = MaterialLocalizations.of(context);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        spacing: 8,
        children: [
          for (final (media, label) in [
            ('images', 'Images'),
            ('videos', 'Videos'),
          ])
            FilterChip(
              label: Text(label),
              selected: filters.media == media,
              onSelected: (selected) => onChanged(
                filters.copyWith(media: () => selected ? media : null),
              ),
            ),
          FilterChip(
            label: const Text('Favourites'),
            selected: filters.favourites,
            onSelected: (selected) =>
                onChanged(filters.copyWith(favourites: selected)),
          ),
          InputChip(
            label: Text(category?.name ?? 'Category'),
            selected: category != null,
            onPressed: () => _pickCategory(context),
            onDeleted: category == null
                ? null
                : () => onChanged(filters.copyWith(category: () => null)),
          ),
          InputChip(
            label: Text(
              added == null
                  ? 'Date added'
                  : '${dates.formatShortDate(added.start)} – '
                        '${dates.formatShortDate(added.end)}',
            ),
            selected: added != null,
            onPressed: () => _pickDates(context),
            onDeleted: added == null
                ? null
                : () => onChanged(filters.copyWith(added: () => null)),
          ),
        ],
      ),
    );
  }

  Future<void> _pickCategory(BuildContext context) async {
    // Or the keyboard comes back afterwards.
    FocusManager.instance.primaryFocus?.unfocus();
    final category = await pickCategory(
      context,
      title: 'Search in category',
      forSearch: true,
    );
    if (category == null) return;
    onChanged(
      filters.copyWith(category: () => (id: category.id, name: category.name)),
    );
  }

  Future<void> _pickDates(BuildContext context) async {
    // Or the keyboard comes back afterwards.
    FocusManager.instance.primaryFocus?.unfocus();
    final today = DateUtils.dateOnly(DateTime.now());
    final added = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDateRange: filters.added,
      helpText: 'Date added',
    );
    if (added != null) onChanged(filters.copyWith(added: () => added));
  }
}
