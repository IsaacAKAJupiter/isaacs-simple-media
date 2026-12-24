import { BadRequestException } from '@nestjs/common';
import { CategoryTag } from 'src/category-tag/entities/category-tag.entity';
import { dataSourceOptions } from 'src/data-source';
import { MediaItem } from 'src/media-item/entities/media-item.entity';
import { DataSource } from 'typeorm';
import { CategoryMediaAction } from './category-media-action';
import { CategoryService } from './category.service';
import { Category } from './entities/category.entity';

describe('Deleting a category', () => {
    let dataSource: DataSource;
    let service: CategoryService;
    let doomed: string;
    let other: string;

    /** Adds a media item to the given categories. */
    async function addItem(
        id: string,
        categoryIDs: string[],
        recycled = false,
    ) {
        await dataSource.getRepository(MediaItem).save({
            id,
            fileName: `${id}.png`,
            contentHash: id,
            mediaType: 'image/png',
            extension: 'png',
            size: 1,
            recycledAt: recycled ? new Date(0) : null,
            categories: categoryIDs.map((id) => ({ id })),
        });
    }

    /** Every item's categories and whether it is in the trash. */
    async function state() {
        const items = await dataSource.getRepository(MediaItem).find({
            relations: { categories: true },
            order: { id: 'ASC' },
        });
        return Object.fromEntries(
            items.map((i) => [
                i.id,
                [i.categories.map((c) => c.name).sort(), i.recycledAt !== null],
            ]),
        );
    }

    beforeEach(async () => {
        dataSource = new DataSource(dataSourceOptions(':memory:'));
        await dataSource.initialize();
        service = new CategoryService(
            dataSource.getRepository(Category),
            dataSource.getRepository(CategoryTag),
        );
        doomed = (await service.create({ name: 'Doomed' })).id;
        other = (await service.create({ name: 'Other' })).id;
        await addItem('both', [doomed, other]);
        await addItem('only', [doomed]);
        await addItem('trashed', [doomed], true);
        await addItem('unrelated', [other]);
    });

    afterEach(() => dataSource.destroy());

    it('keeps the media by default', async () => {
        expect(await service.remove(doomed)).toBeTruthy();
        expect(await service.findOne(doomed)).toBeNull();
        expect(await state()).toEqual({
            both: [['Other'], false],
            only: [[], false],
            trashed: [[], true],
            unrelated: [['Other'], false],
        });
    });

    it('moves the media, including what is in the trash', async () => {
        await service.remove(doomed, CategoryMediaAction.Move, other);
        expect(await service.findOne(doomed)).toBeNull();
        expect(await state()).toEqual({
            both: [['Other'], false],
            only: [['Other'], false],
            trashed: [['Other'], true],
            unrelated: [['Other'], false],
        });
    });

    it('trashes only media that is in no other category', async () => {
        await service.remove(doomed, CategoryMediaAction.Trash);
        expect(await service.findOne(doomed)).toBeNull();
        expect(await state()).toEqual({
            both: [['Other'], false],
            only: [[], true],
            trashed: [[], true],
            unrelated: [['Other'], false],
        });
        const items = dataSource.getRepository(MediaItem);
        const only = await items.findOneByOrFail({ id: 'only' });
        expect(Math.abs(Date.now() - only.recycledAt!.getTime())).toBeLessThan(
            60_000,
        );
        const trashed = await items.findOneByOrFail({ id: 'trashed' });
        expect(trashed.recycledAt!.getTime()).toBe(0);
    });

    it('trashes shared media too when asked', async () => {
        await service.remove(
            doomed,
            CategoryMediaAction.Trash,
            undefined,
            true,
        );
        expect(await service.findOne(doomed)).toBeNull();
        expect(await state()).toEqual({
            both: [['Other'], true],
            only: [[], true],
            trashed: [[], true],
            unrelated: [['Other'], false],
        });
    });

    it('trashes the media and keeps the category', async () => {
        expect(await service.recycleMedia(doomed)).toBe(true);
        const category = await service.findOne(doomed);
        expect(category!.mediaItems.map((i) => i.id)).toEqual(['both']);
        expect(await state()).toEqual({
            both: [['Doomed', 'Other'], false],
            only: [['Doomed'], true],
            trashed: [['Doomed'], true],
            unrelated: [['Other'], false],
        });

        await service.recycleMedia(doomed, true);
        expect((await service.findOne(doomed))!.mediaItems).toEqual([]);
        expect((await state()).both).toEqual([['Doomed', 'Other'], true]);
        expect((await state()).unrelated).toEqual([['Other'], false]);

        expect(await service.recycleMedia('missing')).toBe(false);
    });

    it('changes nothing when the target category is not usable', async () => {
        const before = await state();
        for (const target of [undefined, doomed, 'missing']) {
            await expect(
                service.remove(doomed, CategoryMediaAction.Move, target),
            ).rejects.toBeInstanceOf(BadRequestException);
        }
        expect(await service.findOne(doomed)).not.toBeNull();
        expect(await state()).toEqual(before);
    });

    it('returns null for a category that does not exist', async () => {
        expect(await service.remove('missing')).toBeNull();
    });
});
