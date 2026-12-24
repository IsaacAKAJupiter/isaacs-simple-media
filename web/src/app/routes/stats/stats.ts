import { afterNextRender, Component, computed, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import {
  LibraryStatsDto,
  MediaItemApi,
  MediaItemDto,
  StatsApi,
} from '../../../../typescript-axios';
import { MediaViewer } from '../../components/media-viewer/media-viewer';
import { ConfigService } from '../../services/config';
import { formatBytes } from '../../services/format-bytes';
import { MediaURLService } from '../../services/media-url';

const PAGE_SIZE = 20;

/** Shows how much space the library takes up, and the largest files. */
@Component({
  selector: 'app-stats',
  imports: [RouterLink, MediaViewer],
  templateUrl: './stats.html',
})
export class Stats {
  private readonly router = inject(Router);
  private readonly configService = inject(ConfigService);
  readonly mediaURLService = inject(MediaURLService);

  readonly stats = signal<LibraryStatsDto | null>(null);
  readonly largest = signal<MediaItemDto[]>([]);
  readonly nextCursor = signal<string | null>(null);
  readonly loadFailed = signal(false);
  readonly working = signal(false);
  readonly viewerIndex = signal<number | null>(null);

  readonly totals = computed(() => {
    const stats = this.stats();
    if (!stats) return [];
    return [
      { label: 'Images', count: stats.images.count, size: stats.images.size },
      { label: 'Videos', count: stats.videos.count, size: stats.videos.size },
      { label: 'Thumbnails and streaming copies', count: null, size: stats.generatedSize },
      { label: 'Trash', count: stats.trash.count, size: stats.trash.size },
    ];
  });

  readonly formatBytes = formatBytes;

  private statsApi?: StatsApi;
  private mediaItemApi?: MediaItemApi;

  constructor() {
    afterNextRender(() => {
      if (!this.configService.isProvisioned()) {
        this.router.navigate(['/']);
        return;
      }

      const baseURL = this.configService.getBaseURL();
      this.statsApi = new StatsApi(undefined, baseURL);
      this.mediaItemApi = new MediaItemApi(undefined, baseURL);
      this.load();
    });
  }

  async load() {
    this.loadFailed.set(false);
    try {
      await Promise.all([this.loadStats(), this.loadLargest()]);
    } catch (e) {
      console.error('Failed loading the stats.', e);
      this.loadFailed.set(true);
    }
  }

  async showMore() {
    this.working.set(true);
    try {
      await this.loadLargest(this.nextCursor() ?? undefined);
    } catch {
      alert('Failed loading more files.');
    }
    this.working.set(false);
  }

  async trash(item: MediaItemDto) {
    this.working.set(true);
    try {
      await this.mediaItemApi!.recycleMediaItem(item.id);
      this.largest.update((items) => items.filter((i) => i.id !== item.id));
      await this.loadStats();
    } catch (e) {
      console.error(`Failed moving ${item.id} to the trash.`, e);
      alert(`Failed moving ${item.fileName} to the trash.`);
    }
    this.working.set(false);
  }

  categoryNames(item: MediaItemDto) {
    return item.categories.map((c) => c.name).join(', ') || 'Uncategorised';
  }

  private async loadStats() {
    this.stats.set((await this.statsApi!.libraryStats()).data);
  }

  private async loadLargest(cursor?: string) {
    const { data } = await this.mediaItemApi!.mediaItemsPage('all', 'largest', cursor, PAGE_SIZE);
    this.largest.update((items) => (cursor ? [...items, ...data.items] : data.items));
    this.nextCursor.set(data.nextCursor);
  }
}
