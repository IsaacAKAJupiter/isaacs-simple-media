import { DatePipe } from '@angular/common';
import { afterNextRender, Component, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import {
  CategoryDto,
  DuplicateImageDto,
  DuplicatesApi,
  MediaItemApi,
  MediaItemDto,
} from '../../../../typescript-axios';
import { MediaViewer } from '../../components/media-viewer/media-viewer';
import { ConfigService } from '../../services/config';

interface Group {
  images: DuplicateImageDto[];
  keptIDs: ReadonlySet<string>;
  addCategories: boolean;
}

/** The last thing that was done, and how to take it back. */
interface Undo {
  message: string;
  steps: (() => Promise<unknown>)[];
}

/** Shows images that look the same, to keep one and move the others to the trash. */
@Component({
  selector: 'app-duplicates',
  imports: [DatePipe, RouterLink, MediaViewer],
  templateUrl: './duplicates.html',
})
export class Duplicates {
  private readonly router = inject(Router);
  private readonly configService = inject(ConfigService);

  readonly groups = signal<Group[] | null>(null);
  readonly total = signal(0);
  readonly pending = signal(0);
  readonly loadFailed = signal(false);
  readonly working = signal(false);
  readonly undo = signal<Undo | null>(null);
  readonly viewer = signal<{ items: MediaItemDto[]; index: number } | null>(null);

  private duplicatesApi?: DuplicatesApi;
  private mediaItemApi?: MediaItemApi;

  constructor() {
    afterNextRender(() => {
      if (!this.configService.isProvisioned()) {
        this.router.navigate(['/']);
        return;
      }

      const baseURL = this.configService.getBaseURL();
      this.duplicatesApi = new DuplicatesApi(undefined, baseURL);
      this.mediaItemApi = new MediaItemApi(undefined, baseURL);
      this.run(() => this.load());
    });
  }

  refresh() {
    return this.run(() => this.reload());
  }

  /** Loads the groups after the ones that are shown. */
  showMore() {
    return this.run(() => this.load(this.groups() ?? []));
  }

  toggleKept(group: Group, id: string) {
    const keptIDs = new Set(group.keptIDs);
    if (!keptIDs.delete(id)) keptIDs.add(id);
    this.replaceGroup(group, { ...group, keptIDs });
  }

  toggleAddCategories(group: Group) {
    this.replaceGroup(group, { ...group, addCategories: !group.addCategories });
  }

  trashCount(group: Group) {
    return group.images.length - group.keptIDs.size;
  }

  /** The categories of the trashed images that a kept image isn't in. */
  missingCategories(group: Group): CategoryDto[] {
    const categories = new Map<string, CategoryDto>();
    const kept = group.images.filter((i) => group.keptIDs.has(i.item.id));
    for (const { item } of group.images) {
      if (group.keptIDs.has(item.id)) continue;
      for (const category of item.categories) {
        if (kept.some((k) => !this.isIn(k.item, category))) categories.set(category.id, category);
      }
    }
    return [...categories.values()];
  }

  missingCategoryNames(group: Group) {
    return this.missingCategories(group)
      .map((c) => c.name)
      .join(', ');
  }

  trashOthers(group: Group) {
    const kept = group.images.filter((i) => group.keptIDs.has(i.item.id));
    const trashed = group.images.filter((i) => !group.keptIDs.has(i.item.id));
    if (kept.length === 0 || trashed.length === 0) return;

    return this.run(async () => {
      const steps: Undo['steps'] = [];
      const trashedIDs = new Set<string>();
      try {
        // Categories go first, so that nothing is trashed if that fails.
        if (group.addCategories) {
          for (const category of this.missingCategories(group)) {
            const body = { categoryID: category.id };
            for (const { item } of kept) {
              if (this.isIn(item, category)) continue;
              await this.mediaItemApi!.addMediaItemToCategory(item.id, body);
              steps.push(() => this.mediaItemApi!.removeMediaItemFromCategory(item.id, body));
            }
          }
        }
        for (const { item } of trashed) {
          await this.mediaItemApi!.recycleMediaItem(item.id);
          steps.push(() => this.mediaItemApi!.unRecycleMediaItem(item.id));
          trashedIDs.add(item.id);
        }
      } catch (e) {
        console.error('Failed trashing duplicates.', e);
        alert('That failed. Please try again.');
      }
      if (steps.length === 0) return;

      const count = trashedIDs.size;
      this.undo.set({
        message: `Moved ${count} ${count === 1 ? 'item' : 'items'} to the trash.`,
        steps,
      });
      await this.reload();
    });
  }

  dismiss(group: Group) {
    return this.run(async () => {
      const mediaItemIDs = group.images.map((i) => i.item.id);
      const response = await this.duplicatesApi!.dismissDuplicates({ mediaItemIDs });
      this.undo.set({
        message: 'Marked as not duplicates.',
        steps: [() => this.duplicatesApi!.undoDismissDuplicates(response.data.id)],
      });
      await this.reload();
    });
  }

  undoLast() {
    const undo = this.undo();
    if (!undo) return;

    return this.run(async () => {
      // Steps that are done are dropped, so that trying again does the rest.
      while (undo.steps.length > 0) {
        await undo.steps[undo.steps.length - 1]();
        undo.steps.pop();
      }
      this.undo.set(null);
      await this.reload();
    });
  }

  view(group: Group, index: number) {
    this.viewer.set({ items: group.images.map((i) => i.item), index });
  }

  imgSrc(item: MediaItemDto) {
    return `${this.configService.getBaseURL()}/static/${item.id}.${item.extension}`;
  }

  categoryNames(item: MediaItemDto) {
    return item.categories.map((c) => c.name).join(', ') || 'Uncategorised';
  }

  formatSize(bytes: number) {
    return bytes < 1_000_000
      ? `${Math.max(1, Math.round(bytes / 1000))} KB`
      : `${(bytes / 1_000_000).toFixed(1)} MB`;
  }

  private isIn(item: MediaItemDto, category: CategoryDto) {
    return item.categories.some((c) => c.id === category.id);
  }

  private replaceGroup(group: Group, replacement: Group) {
    this.groups.update((groups) => (groups ?? []).map((g) => (g === group ? replacement : g)));
  }

  /** Runs one action at a time. */
  private async run(action: () => Promise<void>) {
    if (this.working()) return;

    this.working.set(true);
    try {
      await action();
    } catch (e) {
      console.error('Duplicates action failed.', e);
      if (this.groups()) {
        alert('That failed. Please try again.');
      } else {
        this.loadFailed.set(true);
      }
    } finally {
      this.working.set(false);
    }
  }

  /** Loads as many groups as are shown, keeping what was chosen in them. */
  private async reload() {
    const shown = this.groups() ?? [];
    await this.load([], Math.max(50, shown.length), shown);
  }

  private async load(before: Group[] = [], limit?: number, previous: Group[] = []) {
    const response = await this.duplicatesApi!.findDuplicates(before.length, limit);
    const key = (images: DuplicateImageDto[]) => images.map((i) => i.item.id).join();
    const choices = new Map(previous.map((group) => [key(group.images), group]));
    const groups = response.data.groups.map(({ images }): Group => {
      const choice = choices.get(key(images));
      return {
        images,
        // Nothing is picked for the trash up front, as a match can be wrong.
        keptIDs: choice?.keptIDs ?? new Set(images.map((i) => i.item.id)),
        addCategories: choice?.addCategories ?? true,
      };
    });
    this.groups.set([...before, ...groups]);
    this.total.set(response.data.total);
    this.pending.set(response.data.pending);
  }
}
