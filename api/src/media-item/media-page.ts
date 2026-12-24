import { BadRequestException } from '@nestjs/common';
import { ShuffleMedia } from './shuffle';

export enum MediaSort {
    Newest = 'newest',
    Oldest = 'oldest',
    MostViewed = 'most-viewed',
    LeastViewed = 'least-viewed',
    Name = 'name',
    Largest = 'largest',
}

export interface MediaPageOptions {
    /** A category ID, UNCATEGORISED, FAVOURITES, CONTINUE_WATCHING or ALL. */
    category: string;
    sort?: MediaSort;
    /** The nextCursor of the page before. */
    cursor?: string;
    limit?: number;
    /** Words that all have to be in the file name. */
    search?: string;
    media?: ShuffleMedia;
    /** Whether to only return favourites. */
    favourites?: boolean;
    /** Only return what was added at this time or later. */
    from?: Date;
    /** Only return what was added before this time. */
    to?: Date;
}

export const DEFAULT_PAGE_SIZE = 60;
export const MAX_PAGE_SIZE = 500;

/**
 * What to sort `item` by. Equal values are sorted by date and then ID, in the
 * same direction, so that the order is always the same.
 */
export const SORTS: Record<
    MediaSort,
    { value: string; direction: 'ASC' | 'DESC' }
> = {
    [MediaSort.Newest]: { value: 'item.created_at', direction: 'DESC' },
    [MediaSort.Oldest]: { value: 'item.created_at', direction: 'ASC' },
    [MediaSort.MostViewed]: { value: 'item.views', direction: 'DESC' },
    // Negated so that equally viewed items are still newest first.
    [MediaSort.LeastViewed]: { value: '-item.views', direction: 'DESC' },
    [MediaSort.Name]: { value: 'LOWER(item.file_name)', direction: 'ASC' },
    [MediaSort.Largest]: { value: 'item.size', direction: 'DESC' },
};

/** The order of CONTINUE_WATCHING. */
export const LAST_PLAYED = {
    value: 'item.played_at',
    direction: 'DESC',
} as const;

/** The sorted columns of the last item of a page. */
export interface PagePosition {
    value: string | number;
    createdAt: string;
    id: string;
}

/**
 * A cursor holds the values themselves instead of an offset or only an ID, so
 * that the next page is right even if items were removed or viewed since.
 */
export function encodeCursor({ value, createdAt, id }: PagePosition) {
    return Buffer.from(JSON.stringify([value, createdAt, id])).toString(
        'base64url',
    );
}

export function decodeCursor(cursor: string): PagePosition {
    try {
        const [value, createdAt, id] = JSON.parse(
            Buffer.from(cursor, 'base64url').toString(),
        );
        if (
            ['string', 'number'].includes(typeof value) &&
            typeof createdAt === 'string' &&
            typeof id === 'string'
        ) {
            return { value, createdAt, id };
        }
    } catch {
        // Handled below.
    }
    throw new BadRequestException('Invalid cursor.');
}
