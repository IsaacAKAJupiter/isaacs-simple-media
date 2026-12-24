import 'package:shared_preferences/shared_preferences.dart';

/// How long a slideshow can show each picture.
const slideshowSeconds = [3, 5, 10, 30];

const _key = 'slideshow_seconds';

/// Returns the time last chosen on this device, one of [slideshowSeconds].
Future<int> loadSlideshowSeconds() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getInt(_key);
  return slideshowSeconds.contains(saved) ? saved! : 5;
}

Future<void> saveSlideshowSeconds(int seconds) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt(_key, seconds);
}
