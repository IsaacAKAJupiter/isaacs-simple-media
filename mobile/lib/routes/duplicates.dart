import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/routes/media_viewer.dart';
import 'package:isaacs_simple_media_mobile/widgets/duplicate_group_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';

/// Shows images that look the same, to keep one and move the others to the
/// trash.
class DuplicatesRoute extends StatefulWidget {
  const DuplicatesRoute({super.key});

  @override
  State<DuplicatesRoute> createState() => _DuplicatesRouteState();
}

class _DuplicatesRouteState extends State<DuplicatesRoute> {
  static const _pageSize = 50;

  final _duplicatesApi = DuplicatesApi(ApiConfig.dio(), standardSerializers);
  final _mediaItemsApi = MediaItemApi(ApiConfig.dio(), standardSerializers);

  List<DuplicateGroupDto>? _groups;
  int _total = 0;
  int _pending = 0;
  Object? _error;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _load().catchError((Object e) {
      debugPrint('Error loading duplicates: $e');
      if (mounted) setState(() => _error = e);
    });
  }

  /// Loads the first groups again, or adds the ones after those that are shown.
  Future<void> _load({bool more = false}) async {
    final shown = _groups ?? [];
    final response = await _duplicatesApi.findDuplicates(
      offset: more ? shown.length : 0,
      limit: more || shown.length < _pageSize ? _pageSize : shown.length,
    );
    if (!mounted) return;
    final data = response.data!;
    setState(() {
      _groups = [if (more) ...shown, ...data.groups];
      _total = data.total.toInt();
      _pending = data.pending.toInt();
    });
  }

  /// Runs one action at a time.
  Future<void> _run(Future<void> Function() action) async {
    if (_working) return;
    final messenger = ScaffoldMessenger.of(context);
    // Undoing while something else is being done could mix the two up.
    messenger.clearSnackBars();
    setState(() => _working = true);
    try {
      await action();
    } catch (e) {
      debugPrint('Duplicates action failed: $e');
      messenger.showSnackBar(
        const SnackBar(content: Text('That failed. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _trashOthers(
    DuplicateGroupDto group,
    Set<String> keptIDs,
    List<CategoryDto> categories,
  ) {
    final messenger = ScaffoldMessenger.of(context);
    return _run(() async {
      final undoSteps = <Future<void> Function()>[];
      var trashedCount = 0;
      var failed = false;
      try {
        // Categories go first, so that nothing is trashed if that fails.
        for (final category in categories) {
          final body = AddOrRemoveSingleCategoryDto(
            (b) => b..categoryID = category.id,
          );
          for (final image in group.images) {
            final item = image.item;
            if (!keptIDs.contains(item.id)) continue;
            if (isInCategory(item, category.id)) continue;
            await _mediaItemsApi.addMediaItemToCategory(
              id: item.id,
              addOrRemoveSingleCategoryDto: body,
            );
            undoSteps.add(
              () => _mediaItemsApi.removeMediaItemFromCategory(
                id: item.id,
                addOrRemoveSingleCategoryDto: body,
              ),
            );
          }
        }
        for (final image in group.images) {
          final id = image.item.id;
          if (keptIDs.contains(id)) continue;
          await _mediaItemsApi.recycleMediaItem(id: id);
          undoSteps.add(() => _mediaItemsApi.unRecycleMediaItem(id: id));
          trashedCount++;
        }
      } catch (e) {
        debugPrint('Failed trashing duplicates: $e');
        failed = true;
      }

      final moved =
          'Moved $trashedCount ${trashedCount == 1 ? 'item' : 'items'} '
          'to the trash.';
      _showUndo(messenger, failed ? 'That failed. $moved' : moved, undoSteps);
      if (undoSteps.isNotEmpty) await _load();
    });
  }

  Future<void> _dismiss(DuplicateGroupDto group) {
    final messenger = ScaffoldMessenger.of(context);
    return _run(() async {
      final response = await _duplicatesApi.dismissDuplicates(
        createDismissalDto: CreateDismissalDto(
          (b) => b..mediaItemIDs.replace(group.images.map((i) => i.item.id)),
        ),
      );
      final id = response.data!.id;
      _showUndo(messenger, 'Marked as not duplicates.', [
        () => _duplicatesApi.undoDismissDuplicates(id: id),
      ]);
      await _load();
    });
  }

  /// Also works after leaving this screen.
  void _showUndo(
    ScaffoldMessengerState messenger,
    String message,
    List<Future<void> Function()> steps,
  ) {
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        // A snack bar with a button stays until it is dismissed otherwise.
        persist: false,
        action: steps.isEmpty
            ? null
            : SnackBarAction(
                label: 'Undo',
                onPressed: () => _undo(messenger, steps),
              ),
      ),
    );
  }

  Future<void> _undo(
    ScaffoldMessengerState messenger,
    List<Future<void> Function()> steps,
  ) async {
    if (mounted) setState(() => _working = true);
    try {
      // Steps that are done are dropped, so that trying again does the rest.
      while (steps.isNotEmpty) {
        await steps.last();
        steps.removeLast();
      }
      if (mounted) await _load();
    } catch (e) {
      debugPrint('Undo failed: $e');
      _showUndo(messenger, 'Failed undoing.', steps);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _view(DuplicateGroupDto group, int index) {
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      fullscreenDialog: true,
      pageBuilder: (_, _, _) => MediaViewerRoute(
        mediaItems: [for (final image in group.images) image.item],
        initialIndex: index,
        ignoreIncrementViews: true,
        showCategoryInfo: true,
        allowTrash: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_groups == null ? 'Duplicates' : 'Duplicates ($_total)'),
        bottom: _working
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final groups = _groups;
    if (_error != null) return Center(child: Text('Error: $_error'));
    if (groups == null) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: () => _run(_load),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: groups.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) return _buildStatus(groups);
          if (index == groups.length + 1) {
            if (groups.length >= _total) return const SizedBox();
            return TextButton(
              onPressed: _working ? null : () => _run(() => _load(more: true)),
              child: const Text('Show more'),
            );
          }

          final group = groups[index - 1];
          return DuplicateGroupCard(
            // Starts over if the images in the group change.
            key: ValueKey(group.images.map((i) => i.item.id).join(',')),
            images: group.images.toList(),
            onView: (i) => _view(group, i),
            onTrashOthers: _working
                ? null
                : (keptIDs, categories) =>
                      _trashOthers(group, keptIDs, categories),
            onDismiss: _working ? null : () => _dismiss(group),
          );
        },
      ),
    );
  }

  Widget _buildStatus(List<DuplicateGroupDto> groups) {
    final lines = [
      if (groups.isEmpty)
        'No duplicates found.'
      else
        'Nothing is moved to the trash until you choose to.',
      if (_pending > 0)
        'Still checking $_pending ${_pending == 1 ? 'image' : 'images'}. '
            'Pull down to refresh.',
    ];
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Text(lines.join('\n'), textAlign: TextAlign.center),
    );
  }
}
