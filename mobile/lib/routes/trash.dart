import 'package:material_ui/material_ui.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/routes/media_viewer.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_grid_item.dart';
import 'package:openapi/openapi.dart';

class TrashRoute extends StatefulWidget {
  const TrashRoute({super.key});

  @override
  State<TrashRoute> createState() => _TrashRouteState();
}

class _TrashRouteState extends State<TrashRoute> {
  List<MediaItemDto>? _items;
  Object? _error;
  bool _isWorking = false;
  final Set<String> _selectedIDs = {};

  final mediaItemsApi = MediaItemApi(ApiConfig.dio(), standardSerializers);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? [];
    final hasSelection = _selectedIDs.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          hasSelection
              ? '${_selectedIDs.length} selected'
              : _items == null
              ? 'Trash'
              : 'Trash (${items.length})',
        ),
        leading: hasSelection
            ? IconButton(
                tooltip: 'Clear selection',
                icon: const Icon(Icons.close),
                onPressed: _isWorking
                    ? null
                    : () => setState(_selectedIDs.clear),
              )
            : null,
        actions: hasSelection
            ? [
                IconButton(
                  tooltip: 'Restore',
                  icon: const Icon(Icons.restore_from_trash),
                  onPressed: _isWorking ? null : _restoreSelected,
                ),
                IconButton(
                  tooltip: 'Delete forever',
                  icon: const Icon(Icons.delete_forever),
                  onPressed: _isWorking
                      ? null
                      : () => _deleteForever(_selectedIDs.toList()),
                ),
              ]
            : [
                if (items.isNotEmpty)
                  TextButton(
                    onPressed: _isWorking
                        ? null
                        : () => _deleteForever(items.map((i) => i.id).toList()),
                    child: const Text('Empty trash'),
                  ),
              ],
        bottom: _isWorking
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: _buildBody(items),
    );
  }

  Widget _buildBody(List<MediaItemDto> items) {
    if (_error != null) return Center(child: Text('Error: $_error'));
    if (_items == null) return const Center(child: CircularProgressIndicator());
    if (items.isEmpty) return const Center(child: Text('Trash is empty.'));

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return MediaGridItem(
          key: ValueKey(item.id),
          item: item,
          selected: _selectedIDs.contains(item.id),
          onTap: () => _toggleSelected(item.id),
          onLongPress: () => _viewItem(items, index),
        );
      },
    );
  }

  void _toggleSelected(String id) {
    if (_isWorking) return;
    setState(() {
      if (!_selectedIDs.remove(id)) _selectedIDs.add(id);
    });
  }

  void _viewItem(List<MediaItemDto> items, int index) {
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      fullscreenDialog: true,
      pageBuilder: (_, _, _) {
        return MediaViewerRoute(
          mediaItems: items,
          initialIndex: index,
          ignoreIncrementViews: true,
          showCategoryInfo: true,
          allowTrash: false,
        );
      },
    );
  }

  Future<void> _load() async {
    try {
      final response = await mediaItemsApi.recycledMediaItems();
      if (!mounted) return;
      setState(() => _items = response.data?.toList() ?? []);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _restoreSelected() {
    return _runForEach(
      _selectedIDs.toList(),
      (id) => mediaItemsApi.unRecycleMediaItem(id: id),
      failureMessage: (count) => 'Failed restoring $count items.',
    );
  }

  Future<void> _deleteForever(List<String> ids) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          ids.length == 1
              ? 'Delete 1 item forever?'
              : 'Delete ${ids.length} items forever?',
        ),
        content: const Text('This can\'t be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete forever'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await _runForEach(
      ids,
      (id) => mediaItemsApi.deleteItem(id: id),
      failureMessage: (count) => 'Failed deleting $count items.',
    );
  }

  /// Runs an action on each item in turn, and takes the ones that succeed out
  /// of the list.
  Future<void> _runForEach(
    List<String> ids,
    Future<void> Function(String id) action, {
    required String Function(int count) failureMessage,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isWorking = true);

    final doneIDs = <String>{};
    for (final id in ids) {
      try {
        await action(id);
        doneIDs.add(id);
      } catch (e) {
        debugPrint('Trash action failed for $id: $e');
      }
    }

    final failedCount = ids.length - doneIDs.length;
    if (failedCount > 0) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(failedCount))),
      );
    }

    if (!mounted) return;
    setState(() {
      _items = _items?.where((item) => !doneIDs.contains(item.id)).toList();
      _selectedIDs.removeAll(doneIDs);
      _isWorking = false;
    });
  }
}
