import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:openapi/openapi.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands for media without a category in the category lists.
const uncategorisedID = 'uncategorised';

/// The shuffle orders the API knows, with their labels.
const shuffleOrders = {
  'random': 'Fully random',
  'newest': 'Favour newer',
  'least-viewed': 'Favour least viewed',
  'most-viewed': 'Favour most viewed',
};

@immutable
class ShuffleSettings {
  const ShuffleSettings({
    this.order = 'random',
    this.media,
    this.favourites = false,
    this.includeCategories = const [],
    this.excludeCategories = const [],
    this.includeTags = const [],
    this.excludeTags = const [],
  });

  static const _key = 'shuffle_settings';

  /// One of the keys of [shuffleOrders].
  final String order;

  /// Either images, videos or null for both.
  final String? media;

  /// Whether to only shuffle favourites.
  final bool favourites;
  final List<String> includeCategories;
  final List<String> excludeCategories;
  final List<num> includeTags;
  final List<num> excludeTags;

  static Future<ShuffleSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved == null) return const ShuffleSettings();

    try {
      final json = jsonDecode(saved) as Map<String, dynamic>;
      return ShuffleSettings(
        order: json['order'] as String,
        media: json['media'] as String?,
        favourites: json['favourites'] as bool? ?? false,
        includeCategories: List.from(json['includeCategories'] as List),
        excludeCategories: List.from(json['excludeCategories'] as List),
        includeTags: List.from(json['includeTags'] as List),
        excludeTags: List.from(json['excludeTags'] as List),
      );
    } catch (e) {
      debugPrint('Error reading shuffle settings: $e');
      return const ShuffleSettings();
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'order': order,
        'media': media,
        'favourites': favourites,
        'includeCategories': includeCategories,
        'excludeCategories': excludeCategories,
        'includeTags': includeTags,
        'excludeTags': excludeTags,
      }),
    );
  }

  /// Describes what differs from a plain shuffle.
  String get summary {
    final included = includeCategories.length + includeTags.length;
    final excluded = excludeCategories.length + excludeTags.length;
    return [
      if (order != 'random') shuffleOrders[order] ?? order,
      if (media != null) media == 'images' ? 'Images only' : 'Videos only',
      if (favourites) 'Favourites only',
      if (included > 0) '$included included',
      if (excluded > 0) '$excluded left out',
    ].join(' · ');
  }

  /// Shuffles all media with these settings.
  Future<List<MediaItemDto>> shuffleAll() async {
    String? list(List<Object> ids) => ids.isEmpty ? null : ids.join(',');
    final response = await _api().shuffleMediaItems(
      order: order,
      media: media,
      includeCategories: list(includeCategories),
      excludeCategories: list(excludeCategories),
      includeTags: list(includeTags),
      excludeTags: list(excludeTags),
      favourites: favourites ? true : null,
    );
    return response.data?.toList() ?? [];
  }

  /// Shuffles one category, using only the order from these settings.
  Future<List<MediaItemDto>> shuffleCategory(String? categoryID) async {
    final response = await _api().shuffleMediaItems(
      order: order,
      includeCategories: categoryID ?? uncategorisedID,
    );
    return response.data?.toList() ?? [];
  }

  /// Shuffles the favourites, using only the order from these settings.
  Future<List<MediaItemDto>> shuffleFavourites() async {
    final response = await _api().shuffleMediaItems(
      order: order,
      favourites: true,
    );
    return response.data?.toList() ?? [];
  }

  MediaItemApi _api() => MediaItemApi(ApiConfig.dio(), standardSerializers);
}
