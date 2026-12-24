import { ParamMap } from '@angular/router';
import { MediaItemsPageMediaEnum } from '../../../typescript-axios';

/** What to search for. Empty strings match everything. */
export interface MediaFilters {
  search: string;
  media: MediaItemsPageMediaEnum | '';
  /** A category ID or uncategorised. */
  category: string;
  favourites: boolean;
  /** The first and last day it was added, like 2026-12-31. */
  from: string;
  to: string;
}

/** Reads the filters from the address of the page. */
export function filtersFromParams(params: ParamMap): MediaFilters {
  const media = params.get('media');
  return {
    search: params.get('search') ?? '',
    media: media === 'images' || media === 'videos' ? media : '',
    category: params.get('category') ?? '',
    favourites: params.get('favourites') === 'true',
    from: day(params.get('from')),
    to: day(params.get('to')),
  };
}

/** The filters that are set, for the address of the page. */
export function filtersToParams(filters: MediaFilters) {
  return Object.fromEntries(Object.entries(filters).filter(([, value]) => value));
}

/** The time that a day starts here, or a number of days later. */
export function startOfDay(date: string, daysLater = 0): string | undefined {
  if (!date) return undefined;
  const [year, month, day] = date.split('-').map(Number);
  return new Date(year, month - 1, day + daysLater).toISOString();
}

function day(value: string | null) {
  return value && /^\d{4}-\d{2}-\d{2}$/.test(value) && !isNaN(Date.parse(value)) ? value : '';
}
