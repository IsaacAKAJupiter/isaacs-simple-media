import {
  afterNextRender,
  Component,
  computed,
  ElementRef,
  inject,
  signal,
  viewChild,
  ChangeDetectionStrategy,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import {
  CategoriesApi,
  CategoryDto,
  CategoryTagDto,
  CategoryTagsApi,
  MediaItemApi,
  MediaItemDto,
  RemoveMediaEnum,
} from '../../../../typescript-axios';
import { IsmSwitch } from '../../components/ism-switch/ism-switch';
import { MediaViewer } from '../../components/media-viewer/media-viewer';
import { ShuffleSettings } from '../../components/shuffle-settings/shuffle-settings';
import { ConfigService } from '../../services/config';
import { MediaURLService } from '../../services/media-url';
import { PlaybackService } from '../../services/playback';
import { ShuffleService } from '../../services/shuffle';

@Component({
  selector: 'app-categories',
  imports: [FormsModule, RouterLink, IsmSwitch, MediaViewer, ShuffleSettings],
  templateUrl: './categories.html',
  changeDetection: ChangeDetectionStrategy.Eager,
  styleUrl: './categories.css',
})
export class Categories {
  private readonly router = inject(Router);
  private readonly configService = inject(ConfigService);
  private readonly shuffleService = inject(ShuffleService);
  private readonly playbackService = inject(PlaybackService);
  readonly mediaURLService = inject(MediaURLService);

  readonly categories = signal<CategoryDto[] | null>(null);
  readonly newCategoryName = signal<string>('');
  readonly newCategoryDescription = signal<string>('');
  readonly newCategoryTags = signal<number[]>([]);
  readonly categoryTags = signal<CategoryTagDto[] | null>(null);
  readonly newCategoryTagName = signal<string>('');
  readonly newCategoryTagColour = signal<string>('');
  readonly shouldAddToViews = signal<boolean>(true);
  readonly selectedCategoryTags = signal<number[]>([]);
  readonly filter = signal<string>('');
  /** The last played video that is unfinished, and how many there are. */
  readonly watching = signal<{ latest: MediaItemDto; total: number } | null>(null);
  readonly shuffled = signal<MediaItemDto[] | null>(null);
  readonly shuffling = signal<boolean>(false);
  readonly shuffleSummary = this.shuffleService.summary;
  readonly deletingCategory = signal<CategoryDto | null>(null);
  readonly deleteMediaAction = signal<RemoveMediaEnum>('keep');
  readonly deleteMoveTo = signal<string>('');
  readonly deleteIncludeShared = signal<boolean>(false);
  readonly deleteWorking = signal<boolean>(false);
  readonly deleteCounts = computed(() => {
    const items = this.deletingCategory()?.mediaItems ?? [];
    const shared = items.filter((i) => (i.categories ?? []).length > 1).length;
    return { total: items.length, shared, only: items.length - shared };
  });
  readonly otherCategories = computed(() =>
    (this.categories() ?? [])
      .filter((c) => c.id !== this.deletingCategory()?.id)
      .sort((a, b) => a.name.localeCompare(b.name)),
  );
  readonly filteredCategories = computed(() => {
    const categories = this.categories();
    const selectedCategoryTags = this.selectedCategoryTags();
    const filter = this.filter().toLowerCase();
    if (!categories || (!selectedCategoryTags && !filter)) return categories;

    return categories.filter((c) => {
      if (filter && !c.name.toLowerCase().includes(filter)) return false;

      const tagIDs = (c.tags ?? []).map((t) => t.id);
      if (
        selectedCategoryTags.length > 0 &&
        !tagIDs.some((t) => selectedCategoryTags.includes(t))
      ) {
        return false;
      }

      return true;
    });
  });

  private categoriesApi?: CategoriesApi;
  private categoryTagsApi?: CategoryTagsApi;

  private createCategoryDialog =
    viewChild.required<ElementRef<HTMLDialogElement>>('createCategoryDialog');
  private createCategoryTagDialog =
    viewChild.required<ElementRef<HTMLDialogElement>>('createCategoryTagDialog');
  private deleteCategoryDialog =
    viewChild.required<ElementRef<HTMLDialogElement>>('deleteCategoryDialog');

  constructor() {
    afterNextRender(() => {
      if (!this.configService.isProvisioned()) {
        this.router.navigate(['/']);
      }

      this.categoriesApi = new CategoriesApi(undefined, this.configService.getBaseURL());
      this.categoryTagsApi = new CategoryTagsApi(undefined, this.configService.getBaseURL());
      this.loadCategories();
      this.loadWatching();
      this.loadCategoryTags();
      this.loadAddToViews();
    });
  }

  async loadCategories() {
    if (!this.categoriesApi) return;

    const response = await this.categoriesApi.findAll();
    this.categories.set(response.data);
  }

  async loadWatching() {
    try {
      const api = new MediaItemApi(undefined, this.configService.getBaseURL());
      const { data } = await api.mediaItemsPage('continue-watching', undefined, undefined, 1);
      this.watching.set(data.items.length ? { latest: data.items[0], total: data.total } : null);
    } catch (e) {
      console.error('Failed loading unfinished videos.', e);
    }
  }

  async closeShuffled() {
    this.shuffled.set(null);
    await this.playbackService.settled();
    await this.loadWatching();
  }

  async createCategory() {
    if (!this.categoriesApi) return;

    const newCategoryName = this.newCategoryName();
    const newCategoryDescription = this.newCategoryDescription();
    if (!newCategoryName.trim()) return;

    const response = await this.categoriesApi.create({
      name: newCategoryName,
      description: newCategoryDescription,
      tags: this.newCategoryTags(),
    });
    if (response.status !== 201) {
      alert('Error creating category.');
      return;
    }

    this.categories.update((c) => [...(c || []), response.data]);
    this.newCategoryName.set('');
    this.newCategoryDescription.set('');
    this.createCategoryDialog().nativeElement.close();
  }

  async createCategoryTag() {
    if (!this.categoryTagsApi) return;

    const newCategoryTagName = this.newCategoryTagName();
    const newCategoryTagColour = this.newCategoryTagColour();
    if (!newCategoryTagName.trim()) return;

    const response = await this.categoryTagsApi.createCategoryTag({
      name: newCategoryTagName,
      colour: newCategoryTagColour,
    });
    if (response.status !== 201) {
      alert('Error creating category tag.');
      return;
    }

    this.categoryTags.update((c) => [...(c || []), response.data]);
    this.newCategoryTagName.set('');
    this.newCategoryTagColour.set('');
    this.createCategoryTagDialog().nativeElement.close();
  }

  openDeleteCategory(category: CategoryDto) {
    this.deletingCategory.set(category);
    this.deleteMediaAction.set('keep');
    this.deleteMoveTo.set('');
    this.deleteIncludeShared.set(false);
    this.deleteCategoryDialog().nativeElement.showModal();
  }

  async deleteCategory() {
    const category = this.deletingCategory();
    if (!this.categoriesApi || !category || this.deleteWorking()) return;

    const media = this.deleteMediaAction();
    const moveTo = media === 'move' ? this.deleteMoveTo() : undefined;
    if (media === 'move' && !moveTo) return;
    const includeShared = media === 'trash' && this.deleteIncludeShared();

    this.deleteWorking.set(true);
    try {
      await this.categoriesApi.remove(category.id, media, moveTo, includeShared);
    } catch {
      alert('Failed deleting category.');
      return;
    } finally {
      this.deleteWorking.set(false);
    }

    this.deleteCategoryDialog().nativeElement.close();
    this.categories.update((c) => (c || []).filter((sc) => sc.id !== category.id));
    // The other categories list their media, which may have just changed.
    await this.loadCategories();
  }

  async shuffleAll() {
    this.shuffling.set(true);
    try {
      const items = await this.shuffleService.shuffleAll();
      if (items.length > 0) {
        this.shuffled.set(items);
      } else {
        alert('No media matches your shuffle settings.');
      }
    } catch {
      alert('Failed shuffling.');
    } finally {
      this.shuffling.set(false);
    }
  }

  async loadCategoryTags() {
    if (!this.categoryTagsApi) return;

    const response = await this.categoryTagsApi.getCategoryTags();
    this.categoryTags.set(response.data);
  }

  async deleteCategoryTag(id: number) {
    if (!this.categoryTagsApi) return;

    if (!confirm('Are you sure you want to delete this category tag?')) return;

    const response = await this.categoryTagsApi.deleteCategoryTag(id);
    if (response.status !== 200) {
      alert('Failed deleting category tag.');
      return;
    }

    this.categoryTags.update((c) => (c || []).filter((sc) => sc.id !== id));
  }

  toggleTagSelected(id: number, checked: boolean) {
    if (checked) {
      this.selectedCategoryTags.update((s) => [...s, id]);
    } else {
      this.selectedCategoryTags.update((s) => s.filter((i) => i !== id));
    }
  }

  getOptimalTextColor(colour: string): string {
    const rgb = colour.replace('#', '');
    const r = parseInt(rgb.substring(0, 2), 16);
    const g = parseInt(rgb.substring(2, 4), 16);
    const b = parseInt(rgb.substring(4, 6), 16);
    const yiq = (r * 299 + g * 587 + b * 114) / 1000;
    return yiq >= 128 ? '#000000' : '#FFFFFF';
  }

  setAddToViews(value: boolean) {
    this.shouldAddToViews.set(value);

    const convertedValue = value ? '1' : '0';
    const oldValue = window.localStorage.getItem('shouldAddToViews');
    if (oldValue !== convertedValue) {
      window.localStorage.setItem('shouldAddToViews', convertedValue);
    }
  }

  loadAddToViews() {
    const value = window.localStorage.getItem('shouldAddToViews');
    const convertedValue = value === null || value === '1' ? true : false;
    this.shouldAddToViews.set(convertedValue);
  }
}
