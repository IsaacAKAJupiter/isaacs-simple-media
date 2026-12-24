import { ConfigService } from '@nestjs/config';
import { CategoryTag } from 'src/category-tag/entities/category-tag.entity';
import { Category } from 'src/category/entities/category.entity';
import { dataSourceOptions } from 'src/data-source';
import { DataSource } from 'typeorm';
import { MediaItem } from './entities/media-item.entity';
import { MediaItemService } from './media-item.service';
import {
    favouredShuffle,
    ShuffleMedia,
    ShuffleOptions,
    ShuffleOrder,
    UNCATEGORISED,
} from './shuffle';

/** A repeatable random number generator (mulberry32). */
function seeded(seed: number) {
    return () => {
        seed = (seed + 0x6d2b79f5) | 0;
        let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
        t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
}

describe('favouredShuffle', () => {
    const items = Array.from({ length: 20 }, (_, i) => i);

    /** The average place of each item over many shuffles. */
    function averagePlaces(score: (item: number) => number) {
        const random = seeded(1);
        const totals = items.map(() => 0);
        for (let run = 0; run < 4000; run++) {
            favouredShuffle(items, score, random).forEach((item, place) => {
                totals[item] += place / 4000;
            });
        }
        return totals;
    }

    it('keeps every item', () => {
        const shuffled = favouredShuffle(items, (i) => i);
        expect([...shuffled].sort((a, b) => a - b)).toEqual(items);
        expect(favouredShuffle([], () => 0)).toEqual([]);
        expect(favouredShuffle(['a'], () => 0)).toEqual(['a']);
    });

    it('puts higher scores earlier on average, but not always', () => {
        const places = averagePlaces((i) => i);
        expect(places[19]).toBeLessThan(5);
        expect(places[0]).toBeGreaterThan(14);
        expect(places[19]).toBeGreaterThan(1);
    });

    it('treats equal scores equally', () => {
        for (const place of averagePlaces(() => 7)) {
            expect(Math.abs(place - 9.5)).toBeLessThan(0.6);
        }
    });
});

describe('MediaItemService.shuffle', () => {
    let dataSource: DataSource;
    let service: MediaItemService;

    beforeEach(async () => {
        dataSource = new DataSource(dataSourceOptions(':memory:'));
        await dataSource.initialize();
        const items = dataSource.getRepository(MediaItem);
        service = new MediaItemService(
            items,
            dataSource.getRepository(Category),
            {} as never,
            {} as never,
            {} as ConfigService,
            {} as never,
        );

        const tag = await dataSource
            .getRepository(CategoryTag)
            .save({ name: 'Animals', colour: '#ffffff' });
        await dataSource.getRepository(Category).save([
            { id: 'cats', name: 'Cats', tags: [tag] },
            { id: 'dogs', name: 'Dogs', tags: [tag] },
            { id: 'cars', name: 'Cars', tags: [] },
        ]);
        const rows: [string, string, string[], boolean?][] = [
            ['cat', 'image/png', ['cats']],
            ['dog', 'video/mp4', ['dogs']],
            ['car', 'image/gif', ['cars']],
            ['catcar', 'image/png', ['cats', 'cars']],
            ['loose', 'image/png', []],
            ['trashed', 'image/png', ['cats'], true],
        ];
        for (const [id, mediaType, categoryIDs, recycled] of rows) {
            await items.save({
                id,
                fileName: id,
                contentHash: id,
                mediaType,
                extension: 'x',
                size: 1,
                recycledAt: recycled ? new Date() : null,
                categories: categoryIDs.map((id) => ({ id })),
            });
        }
    });

    afterEach(async () => {
        jest.restoreAllMocks();
        await dataSource.destroy();
    });

    async function shuffle(options: ShuffleOptions = {}) {
        const items = await service.shuffle(options);
        return items.map((i) => i.id).sort();
    }

    it('returns everything outside the trash by default', async () => {
        const all = ['car', 'cat', 'catcar', 'dog', 'loose'];
        expect(await shuffle()).toEqual(all);
        for (const order of Object.values(ShuffleOrder)) {
            expect(await shuffle({ order })).toEqual(all);
        }
    });

    it('filters by media type', async () => {
        expect(await shuffle({ media: ShuffleMedia.Videos })).toEqual(['dog']);
        expect(await shuffle({ media: ShuffleMedia.Images })).toEqual([
            'car',
            'cat',
            'catcar',
            'loose',
        ]);
    });

    it('includes media in any chosen category or tag', async () => {
        expect(await shuffle({ includeCategories: ['cars'] })).toEqual([
            'car',
            'catcar',
        ]);
        expect(await shuffle({ includeTags: [1] })).toEqual([
            'cat',
            'catcar',
            'dog',
        ]);
        expect(
            await shuffle({
                includeCategories: ['cars', UNCATEGORISED],
                includeTags: [1],
            }),
        ).toEqual(['car', 'cat', 'catcar', 'dog', 'loose']);
        expect(await shuffle({ includeCategories: ['deleted'] })).toEqual([]);
        expect(await shuffle({ includeTags: [99] })).toEqual([]);
    });

    it('keeps favourites apart, outside the trash', async () => {
        for (const id of ['cat', 'dog', 'trashed']) {
            await service.setFavourite(id, true);
        }
        const favouriteIDs = async () =>
            (await service.favourites()).map((i) => i.id).sort();
        expect(await favouriteIDs()).toEqual(['cat', 'dog']);
        expect(await shuffle({ favourites: true })).toEqual(['cat', 'dog']);
        expect(
            await shuffle({ favourites: true, includeCategories: ['cats'] }),
        ).toEqual(['cat']);
        expect(await shuffle({ favourites: false })).toHaveLength(5);

        await service.setFavourite('dog', false);
        await service.incrementViews('cat');
        expect(await favouriteIDs()).toEqual(['cat']);
        await expect(service.setFavourite('nope', true)).rejects.toThrow(
            'No item.',
        );
    });

    it('lets excluding win over including', async () => {
        expect(await shuffle({ excludeCategories: ['cars'] })).toEqual([
            'cat',
            'dog',
            'loose',
        ]);
        expect(
            await shuffle({ excludeTags: [1], excludeCategories: ['deleted'] }),
        ).toEqual(['car', 'loose']);
        expect(
            await shuffle({
                includeTags: [1],
                excludeCategories: ['cars', UNCATEGORISED],
            }),
        ).toEqual(['cat', 'dog']);
    });

    it('favours by date and views', async () => {
        const items = dataSource.getRepository(MediaItem);
        const old = new Date('2020-01-01');
        await items.update({ size: 1 }, { createdAt: old, views: 5 });
        await items.update({ id: 'cat' }, { createdAt: new Date(), views: 0 });
        await items.update({ id: 'dog' }, { views: 50 });

        jest.spyOn(Math, 'random').mockImplementation(seeded(2));
        const firsts = async (order: ShuffleOrder, id: string) => {
            let count = 0;
            for (let i = 0; i < 150; i++) {
                if ((await service.shuffle({ order }))[0].id === id) count++;
            }
            return count;
        };
        // With no favouring each of the 5 items would come first about 30 times.
        expect(await firsts(ShuffleOrder.Newest, 'cat')).toBeGreaterThan(40);
        expect(await firsts(ShuffleOrder.LeastViewed, 'cat')).toBeGreaterThan(
            40,
        );
        expect(await firsts(ShuffleOrder.MostViewed, 'dog')).toBeGreaterThan(
            40,
        );
    });
});
