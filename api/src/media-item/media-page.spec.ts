import { ConfigService } from '@nestjs/config';
import { Category } from 'src/category/entities/category.entity';
import { dataSourceOptions } from 'src/data-source';
import { DataSource, Repository } from 'typeorm';
import { MediaItem } from './entities/media-item.entity';
import { MediaItemService } from './media-item.service';
import { decodeCursor, MediaPageOptions, MediaSort } from './media-page';
import { ALL, FAVOURITES, ShuffleMedia, UNCATEGORISED } from './shuffle';

describe('MediaItemService.page', () => {
    let dataSource: DataSource;
    let items: Repository<MediaItem>;
    let service: MediaItemService;

    beforeEach(async () => {
        dataSource = new DataSource(dataSourceOptions(':memory:'));
        await dataSource.initialize();
        items = dataSource.getRepository(MediaItem);
        service = new MediaItemService(
            items,
            dataSource.getRepository(Category),
            {} as never,
            {} as never,
            {} as ConfigService,
            {} as never,
        );
        await dataSource.getRepository(Category).save([
            { id: 'cats', name: 'Cats' },
            { id: 'dogs', name: 'Dogs' },
            { id: 'empty', name: 'Empty' },
        ]);

        const rows: [string, string, number, number, string[], boolean?][] = [
            // ID, file name, day, views and categories.
            ['a', 'delta.png', 1, 5, ['cats']],
            ['b', 'Bravo.png', 2, 0, ['cats', 'dogs']],
            ['c', 'alpha.png', 3, 0, ['cats']],
            ['d', 'Charlie.png', 3, 0, ['cats']],
            ['e', 'bravo.png', 3, 9, ['cats']],
            ['trashed', 'x.png', 4, 9, ['cats'], true],
            ['dog', 'x.png', 5, 9, ['dogs']],
            ['loose', 'x.png', 1, 0, []],
            ['loose2', 'y.png', 2, 0, []],
            ['looseTrashed', 'x.png', 1, 0, [], true],
        ];
        for (const [id, fileName, day, views, categories, recycled] of rows) {
            await items.save({
                id,
                fileName,
                contentHash: id,
                mediaType: 'image/png',
                extension: 'png',
                size: 1,
                views,
                createdAt: new Date(2026, 0, day),
                recycledAt: recycled ? new Date() : null,
                categories: categories.map((id) => ({ id })),
            });
        }
    });

    afterEach(() => dataSource.destroy());

    /** The IDs on every page, one string for each page. */
    async function pages(
        options: MediaPageOptions,
        between?: (page: number) => Promise<unknown>,
    ) {
        const result: string[] = [];
        let cursor: string | undefined;
        do {
            const page = await service.page({ ...options, cursor });
            result.push(page.items.map((i) => i.id).join(' '));
            cursor = page.nextCursor ?? undefined;
            if (cursor) await between?.(result.length);
        } while (cursor);
        return result;
    }

    it.each([
        [MediaSort.Newest, 'e d c b a'],
        [MediaSort.Oldest, 'a b c d e'],
        [MediaSort.MostViewed, 'e a d c b'],
        [MediaSort.LeastViewed, 'd c b a e'],
        [MediaSort.Name, 'c b e d a'],
    ])('sorts by %s the same for any page size', async (sort, expected) => {
        for (const limit of [1, 2, 3, 5, 100]) {
            const result = await pages({ category: 'cats', sort, limit });
            expect(result.join(' ')).toBe(expected);
            expect(result).toHaveLength(Math.ceil(5 / limit));
        }
    });

    it('returns the largest of all media first', async () => {
        await items.update('looseTrashed', { size: 100 });
        await items.update('loose', { size: 90 });
        await items.update('b', { size: 80 });
        const result = await pages({
            category: ALL,
            sort: MediaSort.Largest,
            limit: 3,
        });
        expect(result.join(' ')).toBe('loose b dog e d c loose2 a');
    });

    describe('filters', () => {
        /** Everything that matches, by name and one item at a time. */
        async function find(options: Partial<MediaPageOptions>) {
            const result = await pages({
                category: ALL,
                sort: MediaSort.Name,
                limit: 1,
                ...options,
            });
            return result.filter(Boolean).join(' ');
        }

        it('finds all words in any order, whatever their case', async () => {
            expect(await find({ search: 'BRAVO' })).toBe('b e');
            expect(await find({ search: ' ha   al ' })).toBe('c');
            expect(await find({ search: 'alpha bravo' })).toBe('');
            expect(await find({ search: '  ' })).toBe(
                'c b e d a loose dog loose2',
            );
            expect(await find({ search: 'bravo', category: 'dogs' })).toBe('b');
        });

        it('takes special characters literally', async () => {
            await items.update('a', { fileName: '100%_a\\b.png' });
            for (const search of ['%', '_', '\\', '0%_', "'"]) {
                expect(await find({ search })).toBe(search === "'" ? '' : 'a');
            }
        });

        it('filters by type and favourite', async () => {
            await items.update(['a', 'b'], { mediaType: 'video/mp4' });
            await items.update(['b', 'c'], { favourite: true });
            expect(await find({ media: ShuffleMedia.Videos })).toBe('b a');
            expect(
                await find({ media: ShuffleMedia.Images, category: 'cats' }),
            ).toBe('c e d');
            expect(await find({ favourites: true })).toBe('c b');
            expect(await find({ favourites: false, category: 'dogs' })).toBe(
                'b dog',
            );
            const page = await service.page({
                category: ALL,
                media: ShuffleMedia.Videos,
                favourites: true,
            });
            expect(page).toMatchObject({ total: 1, nextCursor: null });
        });

        it('filters by when media was added', async () => {
            const day = (day: number) => new Date(2026, 0, day);
            expect(await find({ from: day(2), to: day(3) })).toBe('b loose2');
            expect(await find({ from: day(3) })).toBe('c e d dog');
            expect(await find({ to: day(2) })).toBe('a loose');

            // The database writes these without milliseconds.
            await dataSource.query(
                `UPDATE media_items SET created_at = '2030-01-01 00:00:00' WHERE id = 'a'`,
            );
            const added = new Date('2030-01-01T00:00:00Z');
            expect(await find({ from: added })).toBe('a');
            expect(await find({ from: day(20), to: added })).toBe('');
        });
    });

    it('sorts by most viewed unless told otherwise', async () => {
        expect(await pages({ category: 'cats' })).toEqual(['e a d c b']);
    });

    it('sorts rows whose date was set by the database', async () => {
        await dataSource.query(
            `UPDATE media_items SET created_at = '2026-03-01 10:00:00' WHERE id IN ('a', 'b', 'c')`,
        );
        expect(
            await pages({ category: 'cats', sort: MediaSort.Newest, limit: 1 }),
        ).toEqual(['c', 'b', 'a', 'e', 'd']);
    });

    it('only returns what is in the category and not in the trash', async () => {
        expect(await pages({ category: 'dogs' })).toEqual(['dog b']);
        expect(await pages({ category: UNCATEGORISED })).toEqual([
            'loose2 loose',
        ]);
        expect(await service.page({ category: 'empty' })).toEqual({
            items: [],
            total: 0,
            nextCursor: null,
        });
    });

    it('pages and sorts the favourites', async () => {
        for (const id of ['b', 'e', 'loose', 'trashed']) {
            await service.setFavourite(id, true);
        }
        const options = { category: FAVOURITES, limit: 2 };
        expect(await pages(options)).toEqual(['e b', 'loose']);
        expect(await pages({ ...options, sort: MediaSort.Newest })).toEqual([
            'e b',
            'loose',
        ]);
        expect((await service.page(options)).total).toBe(3);

        // The cursor still works when its item isn't a favourite any more.
        expect(
            await pages(options, () => service.setFavourite('b', false)),
        ).toEqual(['e b', 'loose']);
    });

    it('returns the total and the categories of each item', async () => {
        const page = await service.page({ category: 'dogs', limit: 1 });
        expect(page.total).toBe(2);
        const next = await service.page({
            category: 'dogs',
            limit: 1,
            cursor: page.nextCursor!,
        });
        expect(next.total).toBe(2);
        expect(next.items[0].categories.map((c) => c.id).sort()).toEqual([
            'cats',
            'dogs',
        ]);
    });

    it('skips nothing when loaded items are viewed or removed', async () => {
        const options = { category: 'cats', limit: 2 };
        // The last loaded item, which the cursor is made from, changes.
        expect(
            await pages(options, (page) =>
                page === 1
                    ? items.update('a', { views: 100 })
                    : items.delete('c'),
            ),
        ).toEqual(['e a', 'd c', 'b']);
    });

    it('limits the page size', async () => {
        const page = await service.page({ category: 'cats', limit: -5 });
        expect(page.items).toHaveLength(1);
    });

    it('rejects unknown categories and broken cursors', async () => {
        await expect(service.page({ category: 'gone' })).rejects.toThrow(
            'No category.',
        );
        for (const cursor of ['nonsense', btoa('[1]'), btoa('{"id":1}')]) {
            expect(() => decodeCursor(cursor)).toThrow('Invalid cursor.');
        }
    });
});
