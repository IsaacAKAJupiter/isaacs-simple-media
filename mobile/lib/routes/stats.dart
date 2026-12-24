import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/format_bytes.dart';
import 'package:isaacs_simple_media_mobile/routes/media_grid.dart';
import 'package:isaacs_simple_media_mobile/routes/media_viewer.dart';
import 'package:isaacs_simple_media_mobile/routes/trash.dart';
import 'package:isaacs_simple_media_mobile/widgets/media_thumbnail.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openapi/openapi.dart';

const _pageSize = 20;

/// Shows how much space the library takes up, and the largest files.
class StatsRoute extends StatefulWidget {
  const StatsRoute({super.key});

  @override
  State<StatsRoute> createState() => _StatsRouteState();
}

class _StatsRouteState extends State<StatsRoute> {
  // The server can take a while to measure a large library.
  final _statsApi = StatsApi(
    ApiConfig.dio()..options.receiveTimeout = const Duration(minutes: 1),
    standardSerializers,
  );
  final _mediaItemsApi = MediaItemApi(ApiConfig.dio(), standardSerializers);

  LibraryStatsDto? _stats;
  List<MediaItemDto> _largest = [];
  String? _nextCursor;
  bool _failed = false;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (stats, page) = await (
        _statsApi.libraryStats(),
        _fetchLargest(null),
      ).wait;
      if (!mounted) return;
      setState(() {
        _stats = stats.data;
        _largest = page.items.toList();
        _nextCursor = page.nextCursor;
        _failed = false;
      });
    } catch (e) {
      debugPrint('Error loading stats: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<MediaPageDto> _fetchLargest(String? cursor) async {
    final response = await _mediaItemsApi.mediaItemsPage(
      category: 'all',
      sort: 'largest',
      cursor: cursor,
      limit: _pageSize,
    );
    return response.data!;
  }

  /// Runs one action at a time.
  Future<void> _run(String failure, Future<void> Function() action) async {
    if (_working) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _working = true);
    try {
      await action();
    } catch (e) {
      debugPrint('$failure $e');
      messenger.showSnackBar(SnackBar(content: Text(failure)));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _showMore() {
    return _run('Failed loading more files.', () async {
      final page = await _fetchLargest(_nextCursor);
      if (!mounted) return;
      setState(() {
        _largest = [..._largest, ...page.items];
        _nextCursor = page.nextCursor;
      });
    });
  }

  Future<void> _trash(MediaItemDto item) {
    final messenger = ScaffoldMessenger.of(context);
    return _run('Failed moving item to trash.', () async {
      await _mediaItemsApi.recycleMediaItem(id: item.id);
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Moved to trash.'),
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await _mediaItemsApi.unRecycleMediaItem(id: item.id);
              } catch (e) {
                debugPrint('Error restoring ${item.id}: $e');
                messenger.showSnackBar(
                  const SnackBar(content: Text('Failed restoring item.')),
                );
                return;
              }
              if (mounted) await _load();
            },
          ),
        ),
      );
      if (mounted) await _load();
    });
  }

  Future<void> _open(Widget route) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => route));
    if (mounted) await _load();
  }

  Future<void> _view(int index) async {
    await showGeneralDialog<void>(
      context: context,
      fullscreenDialog: true,
      pageBuilder: (_, _, _) => MediaViewerRoute(
        mediaItems: _largest,
        initialIndex: index,
        ignoreIncrementViews: true,
        showCategoryInfo: true,
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library stats'),
        bottom: _working
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: stats == null
          ? Center(
              child: _failed
                  ? TextButton(
                      onPressed: () {
                        setState(() => _failed = false);
                        _load();
                      },
                      child: const Text('Failed loading the stats. Try again'),
                    )
                  : const CircularProgressIndicator(),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.paddingOf(context).bottom + 16,
                ),
                children: [
                  ..._buildTotals(stats),
                  _buildHeading('Largest files'),
                  if (_largest.isEmpty)
                    const ListTile(title: Text('No media yet.')),
                  for (final (index, item) in _largest.indexed)
                    _buildLargest(index, item),
                  if (_nextCursor != null)
                    TextButton(
                      onPressed: _working ? null : _showMore,
                      child: const Text('Show more'),
                    ),
                  _buildHeading('Categories'),
                  for (final category in stats.categories)
                    _buildCategory(
                      category.name,
                      category.count,
                      category.size,
                      () => MediaGridRoute(
                        title: category.name,
                        categoryID: category.id,
                      ),
                    ),
                  _buildCategory(
                    'Uncategorised',
                    stats.uncategorised.count,
                    stats.uncategorised.size,
                    () => const MediaGridRoute(title: 'Uncategorised'),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Files in several categories count for each of them.',
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  List<Widget> _buildTotals(LibraryStatsDto stats) {
    final free = stats.diskFree;
    return [
      ListTile(
        title: Text(
          '${formatBytes(stats.totalSize)} used',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        subtitle: free == null
            ? null
            : Text('${formatBytes(free)} free on the server'),
      ),
      _buildTotal(Icons.image_outlined, 'Images', stats.images),
      _buildTotal(Icons.movie_outlined, 'Videos', stats.videos),
      ListTile(
        leading: const Icon(Icons.auto_awesome_motion_outlined),
        title: const Text('Thumbnails and streaming copies'),
        trailing: Text(formatBytes(stats.generatedSize)),
      ),
      ListTile(
        leading: const Icon(Icons.delete_outline),
        title: const Text('Trash'),
        subtitle: Text(
          stats.trash.count == 0
              ? 'Empty'
              : '${_files(stats.trash.count)}. Tap to free the space.',
        ),
        trailing: Text(formatBytes(stats.trash.size)),
        onTap: () => _open(const TrashRoute()),
      ),
    ];
  }

  Widget _buildTotal(IconData icon, String title, MediaTotalDto total) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(_files(total.count)),
      trailing: Text(formatBytes(total.size)),
    );
  }

  Widget _buildHeading(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    );
  }

  Widget _buildLargest(int index, MediaItemDto item) {
    final categories = item.categories.map((c) => c.name).join(', ');
    return ListTile(
      key: ValueKey(item.id),
      leading: SizedBox.square(
        dimension: 48,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: MediaThumbnail(item),
        ),
      ),
      title: Text(item.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${formatBytes(item.size)} · '
        '${categories.isEmpty ? 'Uncategorised' : categories}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: IconButton(
        tooltip: 'Move to trash',
        icon: const Icon(Icons.delete_outline),
        onPressed: _working ? null : () => _trash(item),
      ),
      onTap: () => _view(index),
    );
  }

  Widget _buildCategory(
    String name,
    num count,
    num size,
    Widget Function() route,
  ) {
    return ListTile(
      title: Text(name),
      subtitle: Text(_files(count)),
      trailing: Text(formatBytes(size)),
      onTap: () => _open(route()),
    );
  }

  String _files(num count) => count == 1 ? '1 file' : '$count files';
}
