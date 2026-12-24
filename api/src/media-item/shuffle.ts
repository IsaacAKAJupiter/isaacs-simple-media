export enum ShuffleOrder {
    Random = 'random',
    Newest = 'newest',
    LeastViewed = 'least-viewed',
    MostViewed = 'most-viewed',
}

export enum ShuffleMedia {
    Images = 'images',
    Videos = 'videos',
}

/** Stands for media without a category where a shuffle takes category IDs. */
export const UNCATEGORISED = 'uncategorised';

/** Stands for the favourites where a page takes a category ID. */
export const FAVOURITES = 'favourites';

/**
 * Stands for unfinished videos where a page takes a category ID. They are always
 * sorted by when they were played.
 */
export const CONTINUE_WATCHING = 'continue-watching';

/** Stands for all media where a page takes a category ID. */
export const ALL = 'all';

export interface ShuffleOptions {
    order?: ShuffleOrder;
    media?: ShuffleMedia;
    /** Only shuffles the favourites. */
    favourites?: boolean;
    includeCategories?: string[];
    excludeCategories?: string[];
    includeTags?: number[];
    excludeTags?: number[];
}

/** How much likelier the most favoured item is to come first than the least. */
const FAVOUR = 30;

/**
 * Shuffles items so that the ones with a higher score tend to come earlier. All
 * items are kept, and items with equal scores are equally likely at any place.
 */
export function favouredShuffle<T>(
    items: T[],
    score: (item: T) => number,
    random: () => number = Math.random,
): T[] {
    const scores = items.map(score);
    const ranks = new Map<number, number>();
    [...scores]
        .sort((a, b) => b - a)
        .forEach((s, i) => {
            if (!ranks.has(s)) ranks.set(s, i);
        });

    // Sorting by an exponentially distributed key for each weight is the same as
    // drawing the items one by one with those weights.
    const last = Math.max(items.length - 1, 1);
    return items
        .map((item, i) => {
            const weight = FAVOUR ** -(ranks.get(scores[i])! / last);
            return { item, key: -Math.log(1 - random()) / weight };
        })
        .sort((a, b) => a.key - b.key)
        .map(({ item }) => item);
}
