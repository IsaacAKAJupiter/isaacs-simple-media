import 'dart:io';

import 'package:dio/dio.dart';
import 'package:gal/gal.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Saves the original file to the gallery of this device.
Future<void> saveToDevice(BuildContext context, MediaItemDto item) {
  return _withOriginal(
    context,
    item,
    failure: 'Failed saving to this device.',
    action: (file) async {
      if (item.mediaType.startsWith('video/')) {
        await Gal.putVideo(file.path);
      } else {
        await Gal.putImage(file.path);
      }
      await file.parent.delete(recursive: true);
      return 'Saved to your gallery.';
    },
  );
}

/// Sends the original file to another app.
Future<void> shareMedia(BuildContext context, MediaItemDto item) {
  return _withOriginal(
    context,
    item,
    failure: 'Failed sharing.',
    // The copy is kept, as the other app may still be reading it.
    action: (file) async {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: item.mediaType)]),
      );
      return null;
    },
  );
}

/// The name to save an item under. The extension can differ from the one in the
/// original name, as GIFs become videos.
@visibleForTesting
String originalFileName(MediaItemDto item) {
  final dot = item.fileName.lastIndexOf('.');
  final base = (dot > 0 ? item.fileName.substring(0, dot) : item.fileName)
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_')
      .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
  final short = base.length > 100 ? base.substring(0, 100) : base;
  return '${short.isEmpty ? item.id : short}.${item.extension_}';
}

/// Downloads the original behind a dialog that can cancel it, then runs
/// [action], which returns a message to show.
Future<void> _withOriginal(
  BuildContext context,
  MediaItemDto item, {
  required String failure,
  required Future<String?> Function(File file) action,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final cancelToken = CancelToken();
  final progress = ValueNotifier<double?>(null);

  var dialogOpen = true;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: const Text('Downloading'),
      content: ValueListenableBuilder(
        valueListenable: progress,
        builder: (_, value, _) => LinearProgressIndicator(value: value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    ),
  ).then((_) {
    // Also runs after a download that has finished, where it does nothing.
    dialogOpen = false;
    cancelToken.cancel();
  });
  void closeDialog() {
    if (dialogOpen && navigator.mounted) navigator.pop();
    dialogOpen = false;
  }

  Directory? folder;
  String? message;
  try {
    folder = await _newFolder();
    final file = File('${folder.path}/${originalFileName(item)}');
    await ApiConfig.dio().download(
      '/static/${item.id}.${item.extension_}',
      file.path,
      cancelToken: cancelToken,
      onReceiveProgress: (received, total) {
        if (total > 0) progress.value = received / total;
      },
    );
    if (cancelToken.isCancelled) return;
    closeDialog();
    message = await action(file);
  } catch (e) {
    if (folder != null && folder.existsSync()) {
      folder.deleteSync(recursive: true);
    }
    if (e is DioException && CancelToken.isCancel(e)) return;
    debugPrint('$failure ${item.id}: $e');
    closeDialog();
    message = e is GalException && e.type == GalExceptionType.permissionDenied
        ? "The app isn't allowed to save to your gallery."
        : failure;
  }
  if (message != null) {
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Makes a folder for one download, and removes the ones of earlier days.
Future<Directory> _newFolder() async {
  final cache = await getTemporaryDirectory();
  final parent = Directory('${cache.path}/originals');
  await parent.create(recursive: true);
  final yesterday = DateTime.now().subtract(const Duration(days: 1));
  await for (final old in parent.list()) {
    if ((await old.stat()).modified.isBefore(yesterday)) {
      await old.delete(recursive: true);
    }
  }
  return parent.createTemp();
}
