import {
  afterNextRender,
  Component,
  computed,
  effect,
  ElementRef,
  inject,
  OnDestroy,
  signal,
  viewChild,
  ChangeDetectionStrategy,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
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
} from '../../../../typescript-axios';
import { FileUpload } from '../../components/file-upload/file-upload';
import { MediaViewer } from '../../components/media-viewer/media-viewer';
import { ConfigService } from '../../services/config';
import { ShuffleService } from '../../services/shuffle';
import { UploadService } from '../../services/upload';

@Component({
  selector: 'app-category',
  imports: [RouterLink, FileUpload, MediaViewer, FormsModule],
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

  private masonryLib?: typeof Masonry;
  private imagesOnlyLib?: typeof ImagesLoaded;

  /** Whether this shows the favourites instead of a category. */
  readonly favourites = this.route.snapshot.routeConfig?.path === 'favourites';
  readonly categoryID = signal<string | null>(null);
  readonly category = signal<CategoryDto | null>(null);
  readonly shouldAddToViews = signal<boolean>(false);
  readonly mediaItems = signal<MediaItemDto[] | null>(null);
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
  readonly trashAllCounts = computed(() => {
    const items = this.mediaItems() ?? [];
    const shared = items.filter((i) => (i.categories ?? []).length > 1).length;
    return {
      shared,
      trashing: this.trashAllIncludeShared() ? items.length : items.length - shared,
    };
  });
  private uploadSuccessSubscription?: Subscription;
  private masonry?: Masonry;
  private imagesLoadedCB = this._imagesLoadedCB.bind(this);

  private mediaItemApi?: MediaItemApi;
  private categoriesApi?: CategoriesApi;
  private categoryTagsApi?: CategoryTagsApi;

  private masonryDiv = viewChild<ElementRef<HTMLDivElement>>('masonryDiv');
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
      this.loadMedia();
      this.loadCategories();
      this.loadTags();
      this.loadAddToViews();

      if (this.categoryID()) {
        this.loadCategoryDetails();
      }

      this.uploadSuccessSubscription = this.uploadService.uploadSuccess$.subscribe((mediaItem) => {
        this.mediaItems.update((i) => [...(i ?? []), mediaItem]);
      });

      this.masonryLib = (await import('masonry-layout')).default;
      this.imagesOnlyLib = (await import('imagesloaded')).default;
      this.initMasonry();
    });

    effect(() => {
      this.mediaItems();
      this.initMasonry();
    });
  }

  ngOnDestroy(): void {
    this.uploadSuccessSubscription?.unsubscribe();
    this.destroyMasonry();
  }

  isVideo(item: MediaItemDto) {
    return item.mediaType.startsWith('video/');
  }

  isGIF(item: MediaItemDto) {
    return item.mediaType === 'image/gif';
  }

  mediaImgSrc(item: MediaItemDto) {
    if (this.isVideo(item) || this.isGIF(item)) {
      return `${this.configService.getBaseURL()}/static/thumbnails/${item.id}.png`;
    }

    return `${this.configService.getBaseURL()}/static/${item.id}.${item.extension}`;
  }

  async loadMedia() {
    if (!this.categoriesApi || !this.mediaItemApi) return;

    const categoryID = this.categoryID();
    if (categoryID) {
      const response = await this.categoriesApi.findOne(categoryID);
      this.mediaItems.set(response.data.mediaItems ?? []);
    } else if (this.favourites) {
      const response = await this.mediaItemApi.favouriteMediaItems();
      this.mediaItems.set(response.data);
    } else {
      const response = await this.mediaItemApi.uncategorisedMediaItems();
      this.mediaItems.set(response.data);
    }
  }

  async loadCategoryDetails() {
    const categoryID = this.categoryID();
    if (!categoryID || !this.categoriesApi) return;

    const response = await this.categoriesApi.findOne(categoryID);
    this.category.set(response.data);
  }

  async loadCategories() {
    if (!this.categoriesApi) return;

    const categoryID = this.categoryID();
    const response = await this.categoriesApi.findAll();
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

    this.mediaItems.update((i) => (i ?? []).filter((mi) => !trashedIDs.has(mi.id)));
    this.checkedMediaItems.set(new Set());
  }

  async openTrashAll() {
    this.trashAllIncludeShared.set(false);
    // Items may have been uploaded or moved since the page loaded.
    await this.loadMedia();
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

        // Favourites can be in the category already.
        const item = (this.mediaItems() ?? []).find((mi) => mi.id === i);
        const isIn = (item?.categories ?? []).some((c) => c.id === selectedCategory);
        if (selectedCategory !== 'remove' && !(this.favourites && isIn)) {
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

    this.checkedMediaItems.set(new Set());
    if (this.favourites) {
      await this.loadMedia();
      return;
    }
    this.mediaItems.update((i) => (i ?? []).filter((mi) => !successIDs.has(mi.id)));
  }

  /** Adds the checked items to the favourites, or removes them. */
  async setFavourite(favourite: boolean) {
    if (!this.mediaItemApi) return;

    const ids = Array.from(this.checkedMediaItems());
    const results = await Promise.allSettled(
      ids.map((id) =>
        favourite
          ? this.mediaItemApi!.addToFavourites(id)
          : this.mediaItemApi!.removeFromFavourites(id),
      ),
    );
    const failedAmount = results.filter((r) => r.status === 'rejected').length;
    if (failedAmount > 0) alert(`Failed changing ${failedAmount} favourites.`);

    this.checkedMediaItems.set(new Set());
    await this.loadMedia();
  }

  closeViewer() {
    this.viewer.set(null);
    // Items without a heart stay until now, so that a misclick can be undone.
    if (this.favourites) {
      this.mediaItems.update((items) => (items ?? []).filter((i) => i.favourite));
    }
  }

  selectMedia(item: MediaItemDto) {
    const items = this.mediaItems() ?? [];
    this.viewer.set({ items, index: items.indexOf(item), countViews: true });
    this.addView(item);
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

  private async initMasonry() {
    const masonryDiv = this.masonryDiv();
    if (!masonryDiv?.nativeElement || !this.masonryLib) return;

    this.destroyMasonry();

    this.masonry = new this.masonryLib(masonryDiv.nativeElement, {
      itemSelector: '[data-masonry-item]',
      columnWidth: '[data-masonry-sizer]',
      percentPosition: true,
      transitionDuration: 0,
    });

    this.imagesOnlyLib?.(masonryDiv.nativeElement).on('progress', this.imagesLoadedCB);
  }

  private destroyMasonry() {
    this.masonry?.destroy?.();

    const masonryDiv = this.masonryDiv();
    if (!masonryDiv?.nativeElement) return;

    this.imagesOnlyLib?.(masonryDiv.nativeElement).off('progress', this.imagesLoadedCB);
  }

  private _imagesLoadedCB() {
    this.masonry?.layout?.();
  }

  private loadAddToViews() {
    const value = window.localStorage.getItem('shouldAddToViews');
    const convertedValue = value === null || value === '1' ? true : false;
    this.shouldAddToViews.set(convertedValue);
  }
}
