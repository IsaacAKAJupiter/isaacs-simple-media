import { MediaItemsPageSortEnum } from '../../../typescript-axios';

export const MEDIA_SORTS: { value: MediaItemsPageSortEnum; label: string }[] = [
  { value: 'newest', label: 'Newest' },
  { value: 'oldest', label: 'Oldest' },
  { value: 'most-viewed', label: 'Most viewed' },
  { value: 'least-viewed', label: 'Least viewed' },
  { value: 'name', label: 'Name' },
  { value: 'largest', label: 'Largest' },
];

const STORAGE_KEY = 'mediaSort';

/** The order last chosen in this browser. */
export function loadMediaSort(): MediaItemsPageSortEnum {
  const saved = localStorage.getItem(STORAGE_KEY);
  return MEDIA_SORTS.find((s) => s.value === saved)?.value ?? 'most-viewed';
}

export function saveMediaSort(sort: MediaItemsPageSortEnum) {
  localStorage.setItem(STORAGE_KEY, sort);
}
