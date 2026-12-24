import 'dart:async';

import 'package:dio/dio.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/upload_files.dart';
import 'package:isaacs_simple_media_mobile/widgets/category_picker_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mime/mime.dart';

enum _Status { waiting, uploading, done, duplicate, unsupported, failed }

class _Upload {
  _Upload(this.file)
    : status = file.path == null ? _Status.unsupported : _Status.waiting;

  final UploadFile file;
  _Status status;

  /// Null while the server handles the file after all of it has been sent.
  double? progress = 0;
}

/// Uploads files one at a time and shows how each one goes. Closes with whether
/// anything was uploaded.
class UploadRoute extends StatefulWidget {
  const UploadRoute({
    super.key,
    required this.files,
    this.categoryID,
    this.categoryName,
    this.startNow = false,
  });

  /// The files, which may still be being copied.
  final Future<List<UploadFile>> files;

  /// The category to upload to. The user can change it before starting.
  final String? categoryID;
  final String? categoryName;

  /// Whether to start without asking for a category first.
  final bool startNow;

  /// How long an upload can go without sending anything.
  @visibleForTesting
  static Duration stallTimeout = const Duration(seconds: 60);

  @override
  State<UploadRoute> createState() => _UploadRouteState();
}

class _UploadRouteState extends State<UploadRoute> {
  // An upload can take much longer than other requests, and so can the server
  // when it checks a large file.
  final Dio _dio = ApiConfig.dio()
    ..options.sendTimeout = null
    ..options.receiveTimeout = const Duration(minutes: 10);

  late String? _categoryID = widget.categoryID;
  late String? _categoryName = widget.categoryName;
  List<_Upload>? _uploads;
  CancelToken? _cancelToken;
  bool _started = false;
  bool _working = false;
  bool _unreachable = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    _dio.close();
    for (final upload in _uploads ?? <_Upload>[]) {
      upload.file.deleteCopy();
    }
    super.dispose();
  }

  Future<void> _prepare() async {
    List<UploadFile> files;
    try {
      files = await widget.files;
    } catch (e) {
      debugPrint('Error reading files to upload: $e');
      files = [];
    }
    if (!mounted) {
      for (final file in files) {
        file.deleteCopy();
      }
      return;
    }
    setState(() => _uploads = files.map(_Upload.new).toList());
    if (widget.startNow) await _start();
  }

  int _count(_Status status) =>
      (_uploads ?? []).where((u) => u.status == status).length;

  int get _left => _count(_Status.waiting) + _count(_Status.failed);

  bool get _uploadedAny => _count(_Status.done) > 0;

  /// Uploads everything that isn't uploaded yet, including what failed before.
  Future<void> _start() async {
    if (_working || _left == 0) return;

    final cancelToken = _cancelToken = CancelToken();
    setState(() {
      _started = true;
      _working = true;
      _unreachable = false;
      for (final upload in _uploads!) {
        if (upload.status == _Status.failed) upload.status = _Status.waiting;
      }
    });

    for (final upload in _uploads!) {
      if (upload.status != _Status.waiting) continue;
      await _upload(upload, cancelToken);
      if (!mounted) return;
      if (cancelToken.isCancelled || _unreachable) break;
    }
    setState(() => _working = false);
  }

  Future<void> _upload(_Upload upload, CancelToken stopAll) async {
    setState(() {
      upload.status = _Status.uploading;
      upload.progress = 0;
    });

    // Ends just this upload if the connection is lost without an error.
    final cancelToken = CancelToken();
    unawaited(stopAll.whenCancel.then((_) => cancelToken.cancel()));
    Timer? stalled;
    void watch() {
      stalled?.cancel();
      stalled = Timer(UploadRoute.stallTimeout, cancelToken.cancel);
    }

    _Status status;
    try {
      final file = upload.file;
      final type = lookupMimeType(file.name);
      final data = FormData.fromMap({
        // Fields have to come before the file. A blank category is refused.
        'categoryID': ?_categoryID,
        'file': await MultipartFile.fromFile(
          file.path!,
          filename: file.name,
          contentType: type == null ? null : DioMediaType.parse(type),
        ),
      });
      watch();
      await _dio.post<Object>(
        '/media-item/upload',
        data: data,
        cancelToken: cancelToken,
        onSendProgress: (sent, total) {
          final allSent = sent >= total;
          allSent ? stalled?.cancel() : watch();
          final progress = allSent ? null : sent / total;
          if (!mounted || progress == upload.progress) return;
          setState(() => upload.progress = progress);
        },
      );
      status = _Status.done;
    } catch (e) {
      debugPrint('Error uploading ${upload.file.name}: $e');
      final code = e is DioException ? e.response?.statusCode : null;
      status = switch (code) {
        409 => _Status.duplicate,
        415 => _Status.unsupported,
        _ when stopAll.isCancelled => _Status.waiting,
        _ => _Status.failed,
      };
      // The others would fail as well.
      if (e is DioException &&
          (e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.connectionError)) {
        _unreachable = true;
      }
    } finally {
      stalled?.cancel();
    }

    if (status != _Status.waiting && status != _Status.failed) {
      await upload.file.deleteCopy();
    }
    if (mounted) setState(() => upload.status = status);
  }

  Future<void> _chooseCategory() async {
    final category = await pickCategory(context, title: 'Upload to category');
    if (category == null || !mounted) return;
    setState(() {
      _categoryID = category.id;
      _categoryName = category.name;
    });
  }

  Future<void> _confirmStop() async {
    final stop = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stop uploading?'),
        content: const Text('Files that are already uploaded are kept.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep uploading'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Stop'),
          ),
        ],
      ),
    );
    if (stop != true || !mounted) return;
    _cancelToken?.cancel();
    Navigator.of(context).pop(_uploadedAny);
  }

  @override
  Widget build(BuildContext context) {
    final uploads = _uploads;

    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_working) {
          _confirmStop();
        } else {
          Navigator.of(context).pop(_uploadedAny);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Upload')),
        body: uploads == null
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Preparing files...'),
                  ],
                ),
              )
            : Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(_categoryName ?? 'Uncategorised'),
                    subtitle: const Text('Category'),
                    trailing: _started
                        ? null
                        : TextButton(
                            onPressed: _chooseCategory,
                            child: const Text('Change'),
                          ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: uploads.isEmpty
                        ? const Center(child: Text('No files to upload.'))
                        : ListView.builder(
                            itemCount: uploads.length,
                            itemBuilder: (context, index) =>
                                _buildUpload(uploads[index]),
                          ),
                  ),
                  _buildFooter(uploads),
                ],
              ),
      ),
    );
  }

  Widget _buildUpload(_Upload upload) {
    final (icon, text) = switch (upload.status) {
      _Status.waiting => (Icons.schedule, 'Waiting'),
      _Status.uploading => (Icons.upload, null),
      _Status.done => (Icons.check_circle_outline, 'Uploaded'),
      _Status.duplicate => (Icons.copy_outlined, 'Already in your library'),
      _Status.unsupported => (
        Icons.block,
        upload.file.path == null
            ? "This file couldn't be read"
            : 'Not a photo or video',
      ),
      _Status.failed => (Icons.error_outline, 'Failed'),
    };

    return ListTile(
      leading: Icon(icon),
      title: Text(
        upload.file.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: text == null
          ? Padding(
              padding: const EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(value: upload.progress),
            )
          : Text(text),
    );
  }

  Widget _buildFooter(List<_Upload> uploads) {
    final finished = uploads.length - _left - _count(_Status.uploading);
    final String message;
    if (_working) {
      message = '$finished of ${uploads.length} finished. Keep the app open.';
    } else if (_unreachable) {
      message = "Can't reach the server.";
    } else if (_started) {
      final duplicates = _count(_Status.duplicate);
      final failed = _count(_Status.failed);
      message = [
        '${_count(_Status.done)} uploaded',
        if (duplicates > 0) '$duplicates already there',
        if (failed > 0) '$failed failed',
      ].join(', ');
    } else {
      message = '${uploads.length} ${uploads.length == 1 ? 'file' : 'files'}';
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(child: Text(message)),
            const SizedBox(width: 16),
            if (_working)
              OutlinedButton(
                onPressed: () => _cancelToken?.cancel(),
                child: const Text('Stop'),
              )
            else if (_left > 0)
              FilledButton(
                onPressed: _start,
                child: Text(_started ? 'Try again' : 'Upload'),
              )
            else
              FilledButton(
                onPressed: () => Navigator.of(context).pop(_uploadedAny),
                child: const Text('Done'),
              ),
          ],
        ),
      ),
    );
  }
}
