import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// A file on this device that can be uploaded.
@immutable
class UploadFile {
  const UploadFile({required this.name, required this.path});

  final String name;

  /// Null if the file couldn't be read.
  final String? path;

  /// Deletes the file if it is a copy that was only made for uploading.
  Future<void> deleteCopy() async {
    final path = this.path;
    if (path == null || !Platform.isAndroid) return;
    try {
      final cache = await getTemporaryDirectory();
      final file = File(path);
      if (path.startsWith('${cache.path}/') && await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('Error deleting the copy of $name: $e');
    }
  }
}

/// Lets the user pick photos and videos. Empty if they pick none.
Future<List<UploadFile>> pickUploadFiles() async {
  final files = await ImagePicker().pickMultipleMedia();
  return [
    for (final file in files) UploadFile(name: file.name, path: file.path),
  ];
}

/// Files that another app shared to this one. Only works on Android.
class SharedFiles {
  SharedFiles._();

  static const _channel = MethodChannel('isaacs_simple_media/shared_files');

  /// The last one is told about new files.
  static final List<VoidCallback> _listeners = [];

  static void stopListening(VoidCallback onShared) =>
      _listeners.remove(onShared);

  /// Calls [onShared] when files are waiting, both now and later on.
  static Future<void> listen(VoidCallback onShared) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    _listeners.add(onShared);
    _channel.setMethodCallHandler((_) async => _listeners.lastOrNull?.call());
    try {
      if ((await _channel.invokeMethod<int>('count') ?? 0) > 0) onShared();
    } on MissingPluginException {
      // Not there in tests.
    }
  }

  /// Copies the waiting files, which can take a while for videos. Every file is
  /// only returned once.
  static Future<List<UploadFile>> take() async {
    final files = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'take',
    );
    return [
      for (final file in files ?? <Map<Object?, Object?>>[])
        UploadFile(
          name: file['name']! as String,
          path: file['path'] as String?,
        ),
    ];
  }
}
