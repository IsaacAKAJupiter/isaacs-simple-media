import 'package:isaacs_simple_media_mobile/routes/media_viewer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';

/// Loads shuffled media behind a spinner and opens it in the viewer.
Future<void> showShuffle(
  BuildContext context,
  Future<List<MediaItemDto>> Function() load, {
  required String emptyMessage,
  void Function(String id)? onTrashed,
  void Function(String id)? onRestored,
  void Function(MediaItemDto item)? onFavouriteChanged,
  void Function(MediaItemDto item)? onPlaybackChanged,
  String? currentCategoryID,
}) async {
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => const PopScope(
      canPop: false,
      child: Center(child: CircularProgressIndicator()),
    ),
  );

  List<MediaItemDto> items;
  try {
    items = await load();
  } catch (e) {
    debugPrint('Error shuffling: $e');
    if (navigator.mounted) navigator.pop();
    messenger.showSnackBar(const SnackBar(content: Text('Failed shuffling.')));
    return;
  }

  if (!navigator.mounted) return;
  navigator.pop();
  if (items.isEmpty) {
    messenger.showSnackBar(SnackBar(content: Text(emptyMessage)));
    return;
  }

  await navigator.push(
    PageRouteBuilder<void>(
      opaque: false,
      fullscreenDialog: true,
      transitionDuration: const Duration(milliseconds: 200),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
      pageBuilder: (_, _, _) => MediaViewerRoute(
        mediaItems: items,
        initialIndex: 0,
        ignoreIncrementViews: true,
        showCategoryInfo: true,
        onTrashed: onTrashed,
        onRestored: onRestored,
        onFavouriteChanged: onFavouriteChanged,
        onPlaybackChanged: onPlaybackChanged,
        currentCategoryID: currentCategoryID,
      ),
    ),
  );
}
