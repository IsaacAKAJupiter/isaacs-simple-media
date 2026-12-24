import { Category } from './entities/category.entity';

/**
 * Takes recycled items out of a category that is about to be returned, including
 * its thumbnail. Never save the result, as that would remove the recycled items
 * from the category for good.
 */
export function hideRecycled(category: Category): Category {
    if (category.thumbnail?.recycledAt) category.thumbnail = null;

    if (category.mediaItems) {
        category.mediaItems = category.mediaItems.filter((i) => !i.recycledAt);
        for (const item of category.mediaItems) {
            item.categories?.forEach(hideRecycled);
        }
    }

    return category;
}
