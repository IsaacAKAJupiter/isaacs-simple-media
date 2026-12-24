import 'package:material_ui/material_ui.dart';
import 'package:isaacs_simple_media_mobile/api_config.dart';
import 'package:isaacs_simple_media_mobile/playback.dart';
import 'package:isaacs_simple_media_mobile/routes/duplicates.dart';
import 'package:isaacs_simple_media_mobile/routes/media_grid.dart';
import 'package:isaacs_simple_media_mobile/routes/provision.dart';
import 'package:isaacs_simple_media_mobile/routes/stats.dart';
import 'package:isaacs_simple_media_mobile/routes/trash.dart';
import 'package:isaacs_simple_media_mobile/routes/upload.dart';
import 'package:isaacs_simple_media_mobile/show_shuffle.dart';
import 'package:isaacs_simple_media_mobile/shuffle_settings.dart';
import 'package:isaacs_simple_media_mobile/upload_files.dart';
import 'package:isaacs_simple_media_mobile/widgets/category_card.dart';
import 'package:isaacs_simple_media_mobile/widgets/delete_category_dialog.dart';
import 'package:isaacs_simple_media_mobile/widgets/shuffle_settings_sheet.dart';
import 'package:isaacs_simple_media_mobile/widgets/trash_all_dialog.dart';
import 'package:openapi/openapi.dart';

class CategoriesRoute extends StatefulWidget {
  const CategoriesRoute({super.key});

  @override
  State<CategoriesRoute> createState() => _CategoriesRouteState();
}

class _CategoriesRouteState extends State<CategoriesRoute> {
  List<CategoryDto>? categories;
  List<CategoryTagDto>? categoryTags;
  List<CategoryDto> filteredCategories = [];
  List<num> selectedCategoryTags = [];
  String filter = '';
  ShuffleSettings shuffleSettings = const ShuffleSettings();

  /// The last played video that is unfinished, and how many there are.
  MediaPageDto? watching;

  final mediaItemsApi = MediaItemApi(ApiConfig.dio(), standardSerializers);
  final categoriesApi = CategoriesApi(ApiConfig.dio(), standardSerializers);
  final categoryTagsApi = CategoryTagsApi(ApiConfig.dio(), standardSerializers);

  @override
  void initState() {
    super.initState();

    if (!ApiConfig.isProvisioned()) {
      _redirectToProvision();
    } else {
      _getCategories();
      _getWatching();
      _getCategoryTags();
      _loadShuffleSettings();
      // Only here, so that shared files wait until the app is unlocked.
      SharedFiles.listen(_uploadShared);
    }
  }

  @override
  void dispose() {
    SharedFiles.stopListening(_uploadShared);
    super.dispose();
  }

  void _uploadShared() {
    if (mounted) _upload(SharedFiles.take());
  }

  Future<void> _pickAndUpload() async {
    final files = await pickUploadFiles();
    if (files.isNotEmpty) await _upload(Future.value(files));
  }

  Future<void> _upload(Future<List<UploadFile>> files) async {
    if (!mounted) return;
    final uploaded = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (context) => UploadRoute(files: files)),
    );
    if (uploaded == true && mounted) await _getCategories();
  }

  /// Opens a screen that can change what is in the categories.
  Future<void> _open(Widget route) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => route));
    _refresh();
  }

  void _redirectToProvision() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const ProvisionRoute()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!ApiConfig.isProvisioned()) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        actions: [
          IconButton(
            tooltip: 'Search media',
            icon: const Icon(Icons.search),
            onPressed: () =>
                _open(const MediaGridRoute(title: 'Search', searching: true)),
          ),
          IconButton(
            tooltip: 'Upload',
            icon: const Icon(Icons.upload),
            onPressed: _pickAndUpload,
          ),
          IconButton(
            tooltip: 'Trash',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _open(const TrashRoute()),
          ),
          PopupMenuButton<Widget>(
            tooltip: 'More',
            onSelected: _open,
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: DuplicatesRoute(),
                child: ListTile(
                  leading: Icon(Icons.copy_outlined),
                  title: Text('Duplicates'),
                ),
              ),
              PopupMenuItem(
                value: StatsRoute(),
                child: ListTile(
                  leading: Icon(Icons.bar_chart),
                  title: Text('Library stats'),
                ),
              ),
              PopupMenuItem(
                value: ProvisionRoute(),
                child: ListTile(
                  leading: Icon(Icons.logout),
                  title: Text('Change server'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: categories == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                await _getCategories();
                await _getWatching();
                await _getCategoryTags();
              },
              child: ListView.builder(
                itemCount: filteredCategories.length + 6,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return buildTags();
                  }

                  if (index == 1) {
                    return buildFilterInput();
                  }

                  if (index == 2) {
                    return buildShuffleAllButton();
                  }

                  if (index == 3) {
                    final latest = watching?.items.firstOrNull;
                    if (latest == null) return const SizedBox.shrink();
                    return CategoryCard(
                      category: null,
                      watching: latest,
                      watchingCount: watching!.total,
                      onReturn: _refresh,
                    );
                  }

                  if (index == 4) {
                    return CategoryCard(category: null, onReturn: _refresh);
                  }

                  if (index == 5) {
                    return CategoryCard(
                      category: null,
                      favourites: true,
                      onReturn: _refresh,
                    );
                  }

                  final category = filteredCategories[index - 6];
                  return CategoryCard(
                    category: category,
                    onReturn: _refresh,
                    onDelete: () => _deleteCategory(category),
                    onTrashAll: category.mediaItems?.isNotEmpty ?? false
                        ? () => _trashAll(category)
                        : null,
                  );
                },
              ),
            ),
    );
  }

  Padding buildFilterInput() {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: TextField(
        decoration: const InputDecoration(
          labelText: 'Search categories',
          border: OutlineInputBorder(),
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (value) {
          filter = value;
          setState(() {});
          _filterCategories();
        },
      ),
    );
  }

  Padding buildShuffleAllButton() {
    final summary = shuffleSettings.summary;

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  ),
                  onPressed: _shuffleAll,
                  child: const Text('Shuffle All'),
                ),
              ),
              IconButton(
                tooltip: 'Shuffle settings',
                icon: const Icon(Icons.tune),
                onPressed: _changeShuffleSettings,
              ),
            ],
          ),
          if (summary.isNotEmpty) Text(summary),
        ],
      ),
    );
  }

  Wrap buildTags() {
    return Wrap(
      spacing: 5.0,
      children:
          categoryTags?.map((tag) {
            final rawTagColour = tag.colour.isNotEmpty ? tag.colour : '#000000';
            final tagColour = Color(
              int.parse(rawTagColour.substring(1, 7), radix: 16) + 0xFF000000,
            );
            final isDark = tagColour.computeLuminance() < 0.5;
            final textColour = isDark ? Colors.white : Colors.black;

            return ChoiceChip(
              label: Text(tag.name, style: TextStyle(color: textColour)),
              selected: selectedCategoryTags.contains(tag.id),
              onSelected: (selected) {
                if (selected) {
                  selectedCategoryTags.add(tag.id);
                } else {
                  selectedCategoryTags.remove(tag.id);
                }
                setState(() {});
                _filterCategories();
              },
              backgroundColor: tagColour,
              selectedColor: tagColour,
              checkmarkColor: textColour,
            );
          }).toList() ??
          [],
    );
  }

  void _filterCategories() {
    final filterLower = filter.toLowerCase();
    filteredCategories =
        categories?.where((category) {
          if (filterLower.isNotEmpty &&
              !category.name.toLowerCase().contains(filterLower)) {
            return false;
          }

          final categoryTagIDs =
              category.tags?.map((tag) => tag.id).toList() ?? [];
          if (selectedCategoryTags.isNotEmpty &&
              !categoryTagIDs.any((id) => selectedCategoryTags.contains(id))) {
            return false;
          }

          return true;
        }).toList() ??
        [];
    setState(() {});
  }

  Future<void> _getCategories() async {
    final response = await categoriesApi.findAll();
    if (!mounted) return;
    categories = response.data?.toList() ?? [];
    _filterCategories();
  }

  Future<void> _getWatching() async {
    // A video may have been closed just now.
    await PlaybackSaver.settled;
    try {
      final response = await mediaItemsApi.mediaItemsPage(
        category: continueWatchingID,
        limit: 1,
      );
      if (mounted) setState(() => watching = response.data);
    } catch (e) {
      debugPrint('Error loading unfinished videos: $e');
    }
  }

  void _refresh() {
    if (!mounted) return;
    _getCategories();
    _getWatching();
  }

  Future<void> _deleteCategory(CategoryDto category) async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (context) => DeleteCategoryDialog(
        category: category,
        otherCategories: [
          for (final other in categories ?? <CategoryDto>[])
            if (other.id != category.id) other,
        ],
      ),
    );
    if (deleted != true || !mounted) return;

    categories?.removeWhere((c) => c.id == category.id);
    _filterCategories();
    await _getCategories();
  }

  Future<void> _trashAll(CategoryDto category) async {
    final trashed = await showDialog<bool>(
      context: context,
      builder: (context) => TrashAllDialog(category: category),
    );
    if (trashed == true && mounted) await _getCategories();
  }

  Future<void> _getCategoryTags() async {
    final response = await categoryTagsApi.getCategoryTags();
    categoryTags = response.data?.toList() ?? [];
    setState(() {});
  }

  Future<void> _loadShuffleSettings() async {
    final settings = await ShuffleSettings.load();
    if (mounted) setState(() => shuffleSettings = settings);
  }

  Future<void> _changeShuffleSettings() async {
    final settings = await showModalBottomSheet<ShuffleSettings>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => ShuffleSettingsSheet(
        settings: shuffleSettings,
        categories: categories ?? [],
        tags: categoryTags ?? [],
      ),
    );
    if (settings == null) return;

    await settings.save();
    if (mounted) setState(() => shuffleSettings = settings);
  }

  Future<void> _shuffleAll() {
    return showShuffle(
      context,
      shuffleSettings.shuffleAll,
      emptyMessage: 'No media matches your shuffle settings.',
      onPlaybackChanged: (_) {
        if (mounted) _getWatching();
      },
    );
  }
}
