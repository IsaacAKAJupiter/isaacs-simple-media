import 'package:material_ui/material_ui.dart';

/// What to search for. Null matches everything.
class MediaFilters {
  const MediaFilters({
    this.search = '',
    this.media,
    this.category,
    this.favourites = false,
    this.added,
  });

  /// Words in the file name.
  final String search;

  /// Either images or videos.
  final String? media;

  /// The ID can also be that of uncategorised media.
  final ({String id, String name})? category;
  final bool favourites;

  /// The first and last day it was added.
  final DateTimeRange? added;

  /// The start of the first day, as the API takes it.
  String? get from => added?.start.toUtc().toIso8601String();

  /// The end of the last day.
  String? get to {
    final end = added?.end;
    if (end == null) return null;
    return DateTime(end.year, end.month, end.day + 1).toUtc().toIso8601String();
  }

  /// Functions, as null is a value of its own.
  MediaFilters copyWith({
    String? search,
    String? Function()? media,
    ({String id, String name})? Function()? category,
    bool? favourites,
    DateTimeRange? Function()? added,
  }) {
    return MediaFilters(
      search: search ?? this.search,
      media: media == null ? this.media : media(),
      category: category == null ? this.category : category(),
      favourites: favourites ?? this.favourites,
      added: added == null ? this.added : added(),
    );
  }
}
