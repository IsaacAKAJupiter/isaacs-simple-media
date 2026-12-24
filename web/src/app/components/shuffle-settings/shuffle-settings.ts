import { NgTemplateOutlet } from '@angular/common';
import { Component, computed, ElementRef, inject, input, signal, viewChild } from '@angular/core';
import { CategoryDto, CategoryTagDto } from '../../../../typescript-axios';
import {
  DEFAULT_SHUFFLE_SETTINGS,
  SHUFFLE_ORDERS,
  ShuffleService,
  ShuffleSettings as Settings,
  UNCATEGORISED,
} from '../../services/shuffle';

type Choice = 'include' | 'exclude';

/** A dialog for changing the saved shuffle settings. */
@Component({
  selector: 'app-shuffle-settings',
  imports: [NgTemplateOutlet],
  templateUrl: './shuffle-settings.html',
})
export class ShuffleSettings {
  private readonly shuffleService = inject(ShuffleService);

  readonly categories = input.required<CategoryDto[]>();
  readonly tags = input.required<CategoryTagDto[]>();

  readonly orders = SHUFFLE_ORDERS;
  readonly mediaOptions = [
    { value: null, label: 'Images and videos' },
    { value: 'images', label: 'Images only' },
    { value: 'videos', label: 'Videos only' },
  ] as const;

  readonly order = signal<Settings['order']>('random');
  readonly media = signal<Settings['media']>(null);
  readonly favourites = signal(false);
  readonly categoryChoices = signal<ReadonlyMap<string, Choice>>(new Map());
  readonly tagChoices = signal<ReadonlyMap<number, Choice>>(new Map());

  readonly categoryOptions = computed(() => [
    { id: UNCATEGORISED, name: 'Uncategorised' },
    ...[...this.categories()].sort((a, b) => a.name.localeCompare(b.name)),
  ]);

  private readonly dialog = viewChild.required<ElementRef<HTMLDialogElement>>('dialog');

  open() {
    this.show(this.shuffleService.settings());
    this.dialog().nativeElement.showModal();
  }

  reset() {
    this.show(DEFAULT_SHUFFLE_SETTINGS);
  }

  save() {
    // Only saves choices that are on screen, which drops deleted categories.
    const pick = <T>(ids: T[], choices: ReadonlyMap<T, Choice>, choice: Choice) =>
      ids.filter((id) => choices.get(id) === choice);
    const categoryIDs = this.categoryOptions().map((c) => c.id);
    const tagIDs = this.tags().map((t) => t.id);

    this.shuffleService.save({
      order: this.order(),
      media: this.media(),
      favourites: this.favourites(),
      includeCategories: pick(categoryIDs, this.categoryChoices(), 'include'),
      excludeCategories: pick(categoryIDs, this.categoryChoices(), 'exclude'),
      includeTags: pick(tagIDs, this.tagChoices(), 'include'),
      excludeTags: pick(tagIDs, this.tagChoices(), 'exclude'),
    });
    this.dialog().nativeElement.close();
  }

  cycleCategory(id: string) {
    this.categoryChoices.update((choices) => this.cycle(choices, id));
  }

  cycleTag(id: number) {
    this.tagChoices.update((choices) => this.cycle(choices, id));
  }

  /** Goes from no choice to include, then exclude, then back to no choice. */
  private cycle<T>(choices: ReadonlyMap<T, Choice>, id: T) {
    const next = new Map(choices);
    const choice = next.get(id);
    if (!choice) next.set(id, 'include');
    else if (choice === 'include') next.set(id, 'exclude');
    else next.delete(id);
    return next;
  }

  private show(settings: Settings) {
    const choices = <T>(include: T[], exclude: T[]) =>
      new Map<T, Choice>([
        ...include.map((id): [T, Choice] => [id, 'include']),
        ...exclude.map((id): [T, Choice] => [id, 'exclude']),
      ]);
    this.order.set(settings.order);
    this.media.set(settings.media);
    this.favourites.set(settings.favourites);
    this.categoryChoices.set(choices(settings.includeCategories, settings.excludeCategories));
    this.tagChoices.set(choices(settings.includeTags, settings.excludeTags));
  }
}
