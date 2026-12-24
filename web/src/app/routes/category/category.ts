import {
  afterNextRender,
  afterRenderEffect,
  Component,
  computed,
  ElementRef,
  inject,
  OnDestroy,
  signal,
  viewChild,
  ChangeDetectionStrategy,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, convertToParamMap, Router, RouterLink } from '@angular/router';
import type ImagesLoaded from 'imagesloaded';
import type Masonry from 'masonry-layout';
import { Subscription } from 'rxjs';
import {
  CategoriesApi,
  CategoryDto,
  CategoryTagDto,
  CategoryTagsApi,
  MediaItemApi,
  MediaItemDto,
  MediaItemsPageSortEnum,
} from '../../../../typescript-axios';
import { FileUpload } from '../../components/file-upload/file-upload';
import { MediaViewer } from '../../components/media-viewer/media-viewer';
import { SearchForm } from '../../components/search-form/search-form';
import { ConfigService } from '../../services/config';
import {
  filtersFromParams,
  filtersToParams,
  MediaFilters,
  startOfDay,
} from '../../services/media-filters';
import { loadMediaSort, MEDIA_SORTS, saveMediaSort } from '../../services/media-sort';
import { MediaURLService } from '../../services/media-url';
import { PlaybackService } from '../../services/playback';
import { ShuffleService, UNCATEGORISED } from '../../services/shuffle';
import { UploadService } from '../../services/upload';

@Component({
  selector: 'app-category',
  imports: [RouterLink, FileUpload, MediaViewer, SearchForm, FormsModule],
  templateUrl: './category.html',
  changeDetection: ChangeDetectionStrategy.Eager,
  styleUrl: './category.css',
})
export class Category implements OnDestroy {
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  private readonly configService = inject(ConfigService);
  private readonly uploadService = inject(UploadService);
  private readonly shuffleService = inject(ShuffleService);
  private readonly playbackService = inject(PlaybackService);
  readonly mediaURLService = inject(MediaURLService);

  private masonryLib?: typeof Masonry;
  private imagesOnlyLib?: typeof ImagesLoaded;

  /** Whether this shows the favourites instead of a category. */
  readonly favourites = this.route.snapshot.routeConfig?.path === 'favourites';
  /** Whether this shows the unfinished videos instead of a category. */
  readonly watching = this.route.snapshot.routeConfig?.path === 'continue-watching';
  /** Whether this shows the media that matches the filters. */
  readonly searching = this.route.snapshot.routeConfig?.path === 'search';
  /** Only used for searching, and empty otherwise. */
  readonly filters = signal(
    filtersFromParams(this.searching ? this.route.snapshot.queryParamMap : convertToParamMap({})),
  );
  /** What the API calls these, or null for a category or uncategorised media. */
  readonly collection = this.favourites
    ? 'favourites'
    : this.watching
      ? 'continue-watching'
      : this.searching
        ? 'all'
        : null;
  readonly categoryID = signal<string | null>(null);
  readonly category = signal<CategoryDto | null>(null);
  readonly shouldAddToViews = signal<boolean>(false);
  /** The items loaded so far. */
  readonly mediaItems = signal<MediaItemDto[] | null>(null);
  /** The number of items including those that aren't loaded yet. */
  readonly total = signal<number>(0);
  readonly loadFailed = signal<boolean>(false);
  /** Null when everything is loaded. */
  readonly nextCursor = signal<string | null>(null);
  readonly sort = signal<MediaItemsPageSortEnum>('most-viewed');
  readonly sorts = MEDIA_SORTS;
  readonly viewer = signal<{ items: MediaItemDto[]; index: number; countViews: boolean } | null>(
    null,
  );
  readonly checkedMediaItems = signal<Set<string>>(new Set());
  readonly otherCategories = signal<CategoryDto[]>([]);
  readonly otherCategorySelected = signal<string | null>(null);
  readonly tags = signal<CategoryTagDto[]>([]);
  readonly tagOptions = computed(() => {
    const tags = this.tags();
    const categoryTags = (this.category()?.tags ?? []).map((t) => t.id);
    return tags.filter((t) => !categoryTags.includes(t.id));
  });
  readonly selectedTag = signal<number | null>(null);
  readonly trashAllIncludeShared = signal<boolean>(false);
  readonly trashAllWorking = signal<boolean>(false);
  /** Everything in the category, loaded when asking to trash it. */
  private readonly trashAllItems = signal<MediaItemDto[]>([]);
  readonly trashAllCounts = computed(() => {
    const items = this.trashAllItems();
    const shared = items.filter((i) => (i.categories ?? []).length > 1).length;
    return {
      shared,
      trashing: this.trashAllIncludeShared() ? items.length : items.length - shared,
    };
  });
  private uploadSuccessSubscription?: Subscription;
  private masonry?: Masonry;
  private imagesLoaded?: ImagesLoaded.ImagesLoaded;
  private readonly layout = () => this.masonry?.layout?.();
  private readonly loadMoreIfNeeded = this._loadMoreIfNeeded.bind(this);

  private loadingMore?: Promise<void>;
  /** Goes up when the list starts over, so that older responses are ignored. */
  private loadID = 0;

  private mediaItemApi?: MediaItemApi;
  private categoriesApi?: CategoriesApi;
  private categoryTagsApi?: CategoryTagsApi;

  private masonryDiv = viewChild<ElementRef<HTMLDivElement>>('masonryDiv');
  private gridEnd = viewChild<ElementRef<HTMLDivElement>>('gridEnd');
  private trashAllDialog = viewChild.required<ElementRef<HTMLDialogElement>>('trashAllDialog');

  constructor() {
    afterNextRender(async () => {
      if (!this.configService.isProvisioned()) {
        this.router.navigate(['/']);
      }

      this.mediaItemApi = new MediaItemApi(undefined, this.configService.getBaseURL());
      this.categoriesApi = new CategoriesApi(undefined, this.configService.getBaseURL());
      this.categoryTagsApi = new CategoryTagsApi(undefined, this.configService.getBaseURL());

      this.categoryID.set(this.route.snapshot.paramMap.get('id'));
      this.sort.set(loadMediaSort());
      this.loadMedia();
      this.loadCategories();
      this.loadTags();
      this.loadAddToViews();

      if (this.categoryID()) {
        this.loadCategoryDetails();
      }

      this.uploadSuccessSubscription = this.uploadService.uploadSuccess$.subscribe((mediaItem) => {
        const items = this.mediaItems() ?? [];
        if (items.some((i) => i.id === mediaItem.id)) return;

        this.mediaItems.set(
          this.sort() === 'newest' ? [mediaItem, ...items] : [...items, mediaItem],
        );
        this.total.update((t) => t + 1);
      });

      window.addEventListener('scroll', this.loadMoreIfNeeded, { passive: true });
      window.addEventListener('resize', this.loadMoreIfNeeded);

      this.masonryLib = (await import('masonry-layout')).default;
      this.imagesOnlyLib = (await import('imagesloaded')).default;
      this.updateMasonry();
    });

    afterRenderEffect(() => {
      this.mediaItems();
      this.updateMasonry();
    });
  }

  ngOnDestroy(): void {
    this.uploadSuccessSubscription?.unsubscribe();
    this.stopWatchingImages();
    this.masonry?.destroy?.();
    // This also runs on the server, which has no window.
    if (typeof window === 'undefined') return;
    window.removeEventListener('scroll', this.loadMoreIfNeeded);
    window.removeEventListener('resize', this.loadMoreIfNeeded);
  }

  isVideo(item: MediaItemDto) {
    return item.mediaType.startsWith('video/');
  }

  /** How much of an unfinished video was watched, in percent. */
  progress(item: MediaItemDto) {
    if (!item.playbackPosition || !item.playbackDuration) return null;
    return (item.playbackPosition / item.playbackDuration) * 100;
  }

  isGIF(item: MediaItemDto) {
    return item.mediaType === 'image/gif';
  }

  useOriginal(event: Event, item: MediaItemDto) {
    // The original takes up another amount of space.
    event.target?.addEventListener('load', this.layout, { once: true });
    this.mediaURLService.useOriginal(event, item);
  }

  /** Loads the first page, which replaces the current items. */
  async loadMedia() {
    this.loadID++;
    this.loadingMore = undefined;
    this.nextCursor.set(null);
    await this.loadPage(null);
  }

  /** Adds the next page to the items, if there is one. */
  loadMore(): Promise<void> {
    if (this.loadingMore) return this.loadingMore;
    const cursor = this.nextCursor();
    if (!cursor) return Promise.resolve();

    const loading = this.loadPage(cursor).finally(() => {
      if (this.loadingMore === loading) this.loadingMore = undefined;
    });
    this.loadingMore = loading;
    return loading;
  }

  retryLoading() {
    this.loadFailed.set(false);
    return this.mediaItems() && this.nextCursor() ? this.loadMore() : this.loadMedia();
  }

  private async loadPage(cursor: string | null) {
    if (!this.mediaItemApi) return;

    const loadID = this.loadID;
    const { category, search, media, favourites, from, to } = this.filters();
    try {
      const response = await this.mediaItemApi.mediaItemsPage(
        category || (this.collection ?? this.categoryID() ?? UNCATEGORISED),
        this.sort(),
        cursor ?? undefined,
        undefined,
        search.trim() || undefined,
        media || undefined,
        favourites || undefined,
        startOfDay(from),
        // The last day counts as a whole.
        startOfDay(to, 1),
      );
      if (loadID !== this.loadID) return;

      const { items, total, nextCursor } = response.data;
      // An item can come back if it was uploaded or viewed since it was loaded.
      const loaded = cursor ? (this.mediaItems() ?? []) : [];
      const loadedIDs = new Set(loaded.map((i) => i.id));
      this.nextCursor.set(nextCursor);
      this.total.set(total);
      this.mediaItems.set([...loaded, ...items.filter((i) => !loadedIDs.has(i.id))]);
      this.loadFailed.set(false);
    } catch (e) {
      console.error('Failed loading media.', e);
      if (loadID === this.loadID) this.loadFailed.set(true);
    }
  }

  private _loadMoreIfNeeded() {
    const end = this.gridEnd()?.nativeElement;
    if (!end || this.loadFailed()) return;
    if (end.getBoundingClientRect().top < window.innerHeight * 2) this.loadMore();
  }

  async changeFilters(filters: MediaFilters) {
    this.filters.set(filters);
    this.checkedMediaItems.set(new Set());
    // Keeps the filters when coming back from another page.
    this.router.navigate([], { queryParams: filtersToParams(filters), replaceUrl: true });
    await this.loadMedia();
  }

  async changeSort(sort: MediaItemsPageSortEnum) {
    this.sort.set(sort);
    saveMediaSort(sort);
    this.checkedMediaItems.set(new Set());
    await this.loadMedia();
  }

  private removeItems(ids: Set<string>) {
    this.mediaItems.update((items) => (items ?? []).filter((i) => !ids.has(i.id)));
    this.total.update((t) => t - ids.size);
    this.checkedMediaItems.set(new Set());
  }

  async loadCategoryDetails() {
    const categoryID = this.categoryID();
    if (!categoryID || !this.categoriesApi) return;

    const response = await this.categoriesApi.findOne(categoryID, false);
    this.category.set(response.data);
  }

  async loadCategories() {
    if (!this.categoriesApi) return;

    const categoryID = this.categoryID();
    const response = await this.categoriesApi.findAll(false);
    this.otherCategories.set(
      categoryID ? response.data.filter((c) => c.id !== categoryID) : response.data,
    );
  }

  async loadTags() {
    if (!this.categoryTagsApi) return;

    const response = await this.categoryTagsApi.getCategoryTags();
    this.tags.set(response.data);
  }

  async trashMedia() {
    if (!this.mediaItemApi) return;

    const items = this.checkedMediaItems();
    if (items.size < 1) return;

    const results = await Promise.allSettled(
      Array.from(items).map(async (id) => {
        await this.mediaItemApi!.recycleMediaItem(id);
        return id;
      }),
    );
    const trashedIDs = new Set(results.filter((r) => r.status === 'fulfilled').map((r) => r.value));
    const failedAmount = results.length - trashedIDs.size;
    if (failedAmount > 0) {
      alert(`Failed moving ${failedAmount} items to the trash.`);
    }

    this.removeItems(trashedIDs);
  }

  async openTrashAll() {
    const categoryID = this.categoryID();
    if (!this.categoriesApi || !categoryID) return;

    this.trashAllIncludeShared.set(false);
    try {
      // The page may not have loaded everything that will be trashed.
      const response = await this.categoriesApi.findOne(categoryID);
      this.trashAllItems.set(response.data.mediaItems ?? []);
    } catch {
      alert('Failed loading the media.');
      return;
    }
    this.trashAllDialog().nativeElement.showModal();
  }

  async trashAll() {
    const categoryID = this.categoryID();
    if (!this.categoriesApi || !categoryID || this.trashAllWorking()) return;

    this.trashAllWorking.set(true);
    try {
      await this.categoriesApi.recycleCategoryMedia(categoryID, this.trashAllIncludeShared());
    } catch {
      alert('Failed moving the media to the trash.');
      return;
    } finally {
      this.trashAllWorking.set(false);
    }

    this.trashAllDialog().nativeElement.close();
    this.checkedMediaItems.set(new Set());
    await this.loadMedia();
  }

  async setAsThumbnail() {
    if (!this.categoriesApi) return;

    const items = Array.from(this.checkedMediaItems());
    const category = this.category();
    if (items.length !== 1 || !category) return;

    const item = (this.mediaItems() ?? []).find((i) => i.id === items[0]);
    if (!item) return;

    const result = await this.categoriesApi.update(category.id, { thumbnail: item });
    if (result.status !== 200) {
      alert(`Failed changing category thumbnail.`);
      return;
    }

    this.category.update((c) => (c ? { ...c, thumbnail: item } : null));
    this.checkedMediaItems.set(new Set());
  }

  async moveCategory() {
    if (!this.mediaItemApi) return;

    const items = this.checkedMediaItems();
    const selectedCategory = this.otherCategorySelected();
    if (items.size < 1 || !selectedCategory) return;

    const categoryID = this.categoryID();
    const results = await Promise.allSettled(
      Array.from(items).map(async (i) => {
        if (categoryID) {
          const removeResponse = await this.mediaItemApi!.removeMediaItemFromCategory(i, {
            categoryID,
          });
          if (removeResponse.status !== 200) throw new Error();
        }

        // These can be in the category already.
        const item = (this.mediaItems() ?? []).find((mi) => mi.id === i);
        const isIn = (item?.categories ?? []).some((c) => c.id === selectedCategory);
        if (selectedCategory !== 'remove' && !(this.collection && isIn)) {
          const addResponse = await this.mediaItemApi!.addMediaItemToCategory(i, {
            categoryID: selectedCategory,
          });
          if (addResponse.status !== 200) throw new Error();
        }

        return {
          id: i,
        };
      }),
    );
    const successIDs = new Set(
      results
        .filter(
          (
            i,
          ): i is PromiseFulfilledResult<{
            id: string;
          }> => i.status === 'fulfilled',
        )
        .map((i) => i.value.id),
    );
    const failedAmount = results.length - successIDs.size;
    if (failedAmount > 0) {
      alert(`Failed changing category for ${failedAmount} items.`);
    }

    if (!this.collection) {
      this.removeItems(successIDs);
      return;
    }
    const added = this.otherCategories().find((c) => c.id === selectedCategory);
    for (const item of this.mediaItems() ?? []) {
      if (!added || !successIDs.has(item.id)) continue;
      const categories = item.categories ?? [];
      if (!categories.some((c) => c.id === added.id)) item.categories = [...categories, added];
    }
    this.checkedMediaItems.set(new Set());
  }

  /** Adds the checked items to the favourites, or removes them. */
  async setFavourite(favourite: boolean) {
    if (!this.mediaItemApi) return;

    const changedIDs = new Set<string>();
    const ids = Array.from(this.checkedMediaItems());
    await Promise.allSettled(
      ids.map(async (id) => {
        if (favourite) await this.mediaItemApi!.addToFavourites(id);
        else await this.mediaItemApi!.removeFromFavourites(id);
        changedIDs.add(id);
      }),
    );
    const failedAmount = ids.length - changedIDs.size;
    if (failedAmount > 0) alert(`Failed changing ${failedAmount} favourites.`);

    // Changed here instead of loading again, which would go back to the first page.
    for (const item of this.mediaItems() ?? []) {
      if (changedIDs.has(item.id)) item.favourite = favourite;
    }
    if (this.favourites) this.removeItems(changedIDs);
    else this.checkedMediaItems.set(new Set());
  }

  /** Takes the checked videos off the list of unfinished ones. */
  async forgetPlayback() {
    if (!this.mediaItemApi) return;

    const ids = Array.from(this.checkedMediaItems());
    const results = await Promise.allSettled(ids.map((id) => this.mediaItemApi!.clearPlayback(id)));
    const removedIDs = new Set(ids.filter((_, i) => results[i].status === 'fulfilled'));
    const failedAmount = ids.length - removedIDs.size;
    if (failedAmount > 0) alert(`Failed removing ${failedAmount} items.`);
    this.removeItems(removedIDs);
  }

  async closeViewer() {
    const viewed = this.viewer()?.items ?? [];
    this.viewer.set(null);
    // Items without a heart stay until now, so that a misclick can be undone.
    const removedIDs = new Set(viewed.filter((i) => !i.favourite).map((i) => i.id));
    if (this.favourites && removedIDs.size > 0) this.removeItems(removedIDs);

    if (!viewed.some((i) => this.isVideo(i))) return;
    // Then the items have their new positions, which the grid shows.
    await this.playbackService.settled();
    const finishedIDs = new Set(
      (this.mediaItems() ?? []).filter((i) => !i.playbackPosition).map((i) => i.id),
    );
    if (this.watching && finishedIDs.size > 0) this.removeItems(finishedIDs);
    else this.mediaItems.update((items) => items && [...items]);
  }

  selectMedia(item: MediaItemDto) {
    const items = this.mediaItems() ?? [];
    this.viewer.set({ items, index: items.indexOf(item), countViews: true });
    this.addView(item);
  }

  /** Adds the next page to the viewer, unless it is shuffling. */
  async extendViewer() {
    if (!this.viewer()?.countViews) return;
    await this.loadMore();

    const viewer = this.viewer();
    if (!viewer?.countViews) return;

    const shownIDs = new Set(viewer.items.map((i) => i.id));
    const newItems = (this.mediaItems() ?? []).filter((i) => !shownIDs.has(i.id));
    if (newItems.length > 0) {
      this.viewer.set({ ...viewer, items: [...viewer.items, ...newItems] });
    }
  }

  async shuffle() {
    try {
      const items = this.favourites
        ? await this.shuffleService.shuffleFavourites()
        : await this.shuffleService.shuffleCategory(this.categoryID());
      // The same objects, so that a heart changed in the viewer shows up here.
      const shown = new Map((this.mediaItems() ?? []).map((i) => [i.id, i]));
      const shared = items.map((i) => shown.get(i.id) ?? i);
      if (items.length > 0) this.viewer.set({ items: shared, index: 0, countViews: false });
    } catch {
      alert('Failed shuffling.');
    }
  }

  addView(item: MediaItemDto) {
    if (this.shouldAddToViews() && this.mediaItemApi) {
      this.mediaItemApi.incrementViews(item.id);
      item.views++;
    }
  }

  toggleItemChecked(item: MediaItemDto, checked: boolean) {
    const items = this.checkedMediaItems();
    items[checked ? 'add' : 'delete'](item.id);
    this.checkedMediaItems.set(items);
  }

  getOptimalTextColor(colour: string): string {
    const rgb = colour.replace('#', '');
    const r = parseInt(rgb.substring(0, 2), 16);
    const g = parseInt(rgb.substring(2, 4), 16);
    const b = parseInt(rgb.substring(4, 6), 16);
    const yiq = (r * 299 + g * 587 + b * 114) / 1000;
    return yiq >= 128 ? '#000000' : '#FFFFFF';
  }

  async deleteTag(tag: CategoryTagDto) {
    if (!this.categoriesApi) return;

    const categoryID = this.categoryID();
    if (!categoryID) return;

    const result = await this.categoriesApi.removeTag(categoryID, tag.id);
    if (result.status !== 200) {
      alert(`Failed deleting tag.`);
      return;
    }

    this.category.update((c) =>
      c ? { ...c, tags: (c.tags ?? []).filter((t) => t.id !== tag.id) } : null,
    );
  }

  async addTagToCategory() {
    if (!this.categoriesApi) return;

    const categoryID = this.categoryID();
    if (!categoryID) return;

    const tagID = this.selectedTag();
    if (!tagID) return;

    const tag = this.tags().find((t) => t.id === tagID);
    if (!tag) return;

    const result = await this.categoriesApi.addTag(categoryID, { tagID });
    if (result.status !== 201) {
      alert(`Failed adding tag.`);
      return;
    }

    this.category.update((c) => (c ? { ...c, tags: [...(c.tags ?? []), tag] } : null));
    this.selectedTag.set(null);
  }

  /** Lays out the items that are in the page now. */
  private updateMasonry() {
    const masonryDiv = this.masonryDiv()?.nativeElement;
    if (!masonryDiv || !this.masonryLib || !this.imagesOnlyLib) return;

    if (this.masonry) {
      this.masonry.reloadItems?.();
      this.masonry.layout?.();
    } else {
      this.masonry = new this.masonryLib(masonryDiv, {
        itemSelector: '[data-masonry-item]',
        columnWidth: '[data-masonry-sizer]',
        percentPosition: true,
        transitionDuration: 0,
      });
    }

    this.stopWatchingImages();
    this.imagesLoaded = this.imagesOnlyLib(masonryDiv);
    this.imagesLoaded.on('progress', this.layout);
    // Images have no height until they load, so before that the end of the page
    // always seems near.
    this.imagesLoaded.on('always', this.loadMoreIfNeeded);
  }

  private stopWatchingImages() {
    this.imagesLoaded?.off('progress', this.layout);
    this.imagesLoaded?.off('always', this.loadMoreIfNeeded);
  }

  private loadAddToViews() {
    const value = window.localStorage.getItem('shouldAddToViews');
    const convertedValue = value === null || value === '1' ? true : false;
    this.shouldAddToViews.set(convertedValue);
  }
}
