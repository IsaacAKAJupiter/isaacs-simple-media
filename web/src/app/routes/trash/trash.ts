import { afterNextRender, Component, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { MediaItemApi, MediaItemDto } from '../../../../typescript-axios';
import { MediaViewer } from '../../components/media-viewer/media-viewer';
import { ConfigService } from '../../services/config';

@Component({
  selector: 'app-trash',
  imports: [RouterLink, MediaViewer],
  templateUrl: './trash.html',
})
export class Trash {
  private readonly router = inject(Router);
  private readonly configService = inject(ConfigService);

  readonly items = signal<MediaItemDto[] | null>(null);
  readonly loadFailed = signal(false);
  readonly working = signal(false);
  readonly checkedIDs = signal<ReadonlySet<string>>(new Set());
  readonly viewer = signal<{ items: MediaItemDto[]; index: number } | null>(null);

  private mediaItemApi?: MediaItemApi;

  constructor() {
    afterNextRender(() => {
      if (!this.configService.isProvisioned()) {
        this.router.navigate(['/']);
        return;
      }

      this.mediaItemApi = new MediaItemApi(undefined, this.configService.getBaseURL());
      this.load();
    });
  }

  async load() {
    try {
      const response = await this.mediaItemApi!.recycledMediaItems();
      this.items.set(response.data);
    } catch {
      this.loadFailed.set(true);
    }
  }

  toggleChecked(id: string) {
    this.checkedIDs.update((ids) => {
      const newIDs = new Set(ids);
      if (!newIDs.delete(id)) newIDs.add(id);
      return newIDs;
    });
  }

  async restoreChecked() {
    const failed = await this.runForEach([...this.checkedIDs()], (id) =>
      this.mediaItemApi!.unRecycleMediaItem(id),
    );
    if (failed > 0) alert(`Failed restoring ${failed} items.`);
  }

  async deleteChecked() {
    await this.deleteForever([...this.checkedIDs()]);
  }

  async emptyTrash() {
    await this.deleteForever((this.items() ?? []).map((i) => i.id));
  }

  imgSrc(item: MediaItemDto) {
    const baseURL = this.configService.getBaseURL();
    return this.isVideo(item) || item.mediaType === 'image/gif'
      ? `${baseURL}/static/thumbnails/${item.id}.png`
      : `${baseURL}/static/${item.id}.${item.extension}`;
  }

  isVideo(item: MediaItemDto) {
    return item.mediaType.startsWith('video/');
  }

  private async deleteForever(ids: string[]) {
    const items = ids.length === 1 ? 'this item' : `these ${ids.length} items`;
    if (!confirm(`Delete ${items} forever? This can't be undone.`)) return;

    const failed = await this.runForEach(ids, (id) => this.mediaItemApi!.deleteItem(id));
    if (failed > 0) alert(`Failed deleting ${failed} items.`);
  }

  /**
   * Runs an action on each item in turn and takes the ones that succeed out of
   * the list. Returns how many failed.
   */
  private async runForEach(ids: string[], action: (id: string) => Promise<unknown>) {
    this.working.set(true);

    const doneIDs = new Set<string>();
    for (const id of ids) {
      try {
        await action(id);
        doneIDs.add(id);
      } catch (e) {
        console.error(`Trash action failed for ${id}.`, e);
      }
    }

    this.items.update((items) => (items ?? []).filter((i) => !doneIDs.has(i.id)));
    this.checkedIDs.update((checked) => new Set([...checked].filter((id) => !doneIDs.has(id))));
    this.working.set(false);
    return ids.length - doneIDs.size;
  }
}
