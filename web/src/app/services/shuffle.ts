import { isPlatformBrowser } from '@angular/common';
import { computed, inject, Injectable, PLATFORM_ID, signal } from '@angular/core';
import {
  MediaItemApi,
  MediaItemDto,
  ShuffleMediaItemsMediaEnum,
  ShuffleMediaItemsOrderEnum,
} from '../../../typescript-axios';
import { ConfigService } from './config';

/** Stands for media without a category in the category lists. */
export const UNCATEGORISED = 'uncategorised';

export interface ShuffleSettings {
  order: ShuffleMediaItemsOrderEnum;
  media: ShuffleMediaItemsMediaEnum | null;
  favourites: boolean;
  includeCategories: string[];
  excludeCategories: string[];
  includeTags: number[];
  excludeTags: number[];
}

export const DEFAULT_SHUFFLE_SETTINGS: ShuffleSettings = {
  order: 'random',
  media: null,
  favourites: false,
  includeCategories: [],
  excludeCategories: [],
  includeTags: [],
  excludeTags: [],
};

export const SHUFFLE_ORDERS: { value: ShuffleMediaItemsOrderEnum; label: string }[] = [
  { value: 'random', label: 'Fully random' },
  { value: 'newest', label: 'Favour newer' },
  { value: 'least-viewed', label: 'Favour least viewed' },
  { value: 'most-viewed', label: 'Favour most viewed' },
];

const STORAGE_KEY = 'shuffleSettings';

@Injectable({ providedIn: 'root' })
export class ShuffleService {
  private readonly isBrowser = isPlatformBrowser(inject(PLATFORM_ID));
  private readonly configService = inject(ConfigService);

  readonly settings = signal<ShuffleSettings>(this.load());

  /** Describes the settings that differ from a plain shuffle. */
  readonly summary = computed(() => {
    const s = this.settings();
    const parts: string[] = [];
    if (s.order !== 'random') {
      parts.push(SHUFFLE_ORDERS.find((o) => o.value === s.order)?.label ?? '');
    }
    if (s.media) parts.push(s.media === 'images' ? 'Images only' : 'Videos only');
    if (s.favourites) parts.push('Favourites only');
    const included = s.includeCategories.length + s.includeTags.length;
    const excluded = s.excludeCategories.length + s.excludeTags.length;
    if (included > 0) parts.push(`${included} included`);
    if (excluded > 0) parts.push(`${excluded} left out`);
    return parts.join(' · ');
  });

  save(settings: ShuffleSettings) {
    this.settings.set(settings);
    localStorage.setItem(STORAGE_KEY, JSON.stringify(settings));
  }

  /** Shuffles all media with the saved settings. */
  async shuffleAll(): Promise<MediaItemDto[]> {
    const s = this.settings();
    const list = (ids: (string | number)[]) => (ids.length > 0 ? ids.join(',') : undefined);
    const response = await this.api().shuffleMediaItems(
      s.order,
      s.media ?? undefined,
      list(s.includeCategories),
      list(s.excludeCategories),
      list(s.includeTags),
      list(s.excludeTags),
      s.favourites || undefined,
    );
    return response.data;
  }

  /** Shuffles one category, using only the order from the saved settings. */
  async shuffleCategory(categoryID: string | null): Promise<MediaItemDto[]> {
    const response = await this.api().shuffleMediaItems(
      this.settings().order,
      undefined,
      categoryID ?? UNCATEGORISED,
    );
    return response.data;
  }

  /** Shuffles the favourites, using only the order from the saved settings. */
  async shuffleFavourites(): Promise<MediaItemDto[]> {
    const response = await this.api().shuffleMediaItems(
      this.settings().order,
      undefined,
      undefined,
      undefined,
      undefined,
      undefined,
      true,
    );
    return response.data;
  }

  private api() {
    return new MediaItemApi(undefined, this.configService.getBaseURL());
  }

  private load(): ShuffleSettings {
    if (!this.isBrowser) return DEFAULT_SHUFFLE_SETTINGS;

    try {
      const saved = JSON.parse(localStorage.getItem(STORAGE_KEY) ?? '{}');
      return { ...DEFAULT_SHUFFLE_SETTINGS, ...saved };
    } catch {
      return DEFAULT_SHUFFLE_SETTINGS;
    }
  }
}
