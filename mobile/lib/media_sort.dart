import 'package:shared_preferences/shared_preferences.dart';

/// The orders of a media grid that the API knows, with their labels.
const mediaSorts = {
  'newest': 'Newest',
  'oldest': 'Oldest',
  'most-viewed': 'Most viewed',
  'least-viewed': 'Least viewed',
  'name': 'Name',
  'largest': 'Largest',
};

const _key = 'media_sort';

/// Returns the order last chosen on this device, one of [mediaSorts].
Future<String> loadMediaSort() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString(_key);
  return mediaSorts.containsKey(saved) ? saved! : 'most-viewed';
}

Future<void> saveMediaSort(String sort) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_key, sort);
}
