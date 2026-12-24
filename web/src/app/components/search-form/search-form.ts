import { Component, input, model, OnDestroy } from '@angular/core';
import { CategoryDto } from '../../../../typescript-axios';
import { MediaFilters } from '../../services/media-filters';

/** How long to wait for more typing before searching, in milliseconds. */
const TYPING_DELAY = 300;

/** The fields to search media with. */
@Component({
  selector: 'app-search-form',
  templateUrl: './search-form.html',
})
export class SearchForm implements OnDestroy {
  readonly filters = model.required<MediaFilters>();
  readonly categories = input<CategoryDto[]>([]);

  private typingTimer?: ReturnType<typeof setTimeout>;

  ngOnDestroy() {
    clearTimeout(this.typingTimer);
  }

  type(search: string) {
    clearTimeout(this.typingTimer);
    this.typingTimer = setTimeout(() => this.change({ search }), TYPING_DELAY);
  }

  change(changed: Partial<MediaFilters>) {
    this.filters.update((filters) => ({ ...filters, ...changed }));
  }
}
