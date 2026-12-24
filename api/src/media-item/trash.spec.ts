import { Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { access, mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { CategoryTag } from 'src/category-tag/entities/category-tag.entity';
import { CategoryService } from 'src/category/category.service';
import { Category } from 'src/category/entities/category.entity';
import { dataSourceOptions } from 'src/data-source';
import { JobsService } from 'src/jobs/jobs.service';
import { DataSource } from 'typeorm';
import { MediaItem } from './entities/media-item.entity';
import { MediaItemService } from './media-item.service';

const PNG = Buffer.from(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    'base64',
);
const DAY = 86_400_000;

describe('Trash', () => {
    let root: string;
    let dataSource: DataSource;
    let categories: CategoryService;
    let mediaItems: MediaItemService;
    let jobs: JobsService;
    let config: Record<string, unknown>;

    const itemPath = (item: MediaItem) =>
        join(root, 'upload', `${item.id}.${item.extension}`);
    const exists = (path: string) =>
        access(path).then(
            () => true,
            () => false,
        );

    /** Uploads a PNG. Files with the same content count as duplicates. */
    async function upload(content: string, categoryID?: string) {
        const path = join(root, `upload-${content}`);
        await writeFile(path, Buffer.concat([PNG, Buffer.from(content)]));
        const result = await mediaItems.create({
            file: {
                path,
                originalname: `${content}.png`,
                mimetype: 'image/png',
            },
            categoryID,
            deleteOnFail: true,
        });
        if (result.result !== 'success') throw new Error(result.result);
        expect(await exists(path)).toBe(false);
        return result.mediaItem;
    }

    async function itemIDs(categoryID: string) {
        const category = await categories.findOne(categoryID);
        return category!.mediaItems.map((i) => i.id);
    }

    beforeEach(async () => {
        Logger.overrideLogger(false);
        root = await mkdtemp(join(tmpdir(), 'ism-trash-'));
        await mkdir(join(root, 'upload'));
        config = { UPLOAD_DIRECTORY: join(root, 'upload') };

        dataSource = new DataSource(dataSourceOptions(':memory:'));
        await dataSource.initialize();

        const configService = {
            get: (key: string) => config[key],
        } as unknown as ConfigService;
        const itemRepository = dataSource.getRepository(MediaItem);
        const categoryRepository = dataSource.getRepository(Category);
        const queue = { add: jest.fn() } as never;
        jobs = new JobsService(itemRepository, configService);
        categories = new CategoryService(
            categoryRepository,
            dataSource.getRepository(CategoryTag),
        );
        mediaItems = new MediaItemService(
            itemRepository,
            categoryRepository,
            queue,
            queue,
            configService,
            jobs,
        );
    });

    afterEach(async () => {
        await dataSource.destroy();
        await rm(root, { recursive: true, force: true });
    });

    it('hides a recycled item everywhere until it is restored', async () => {
        const category = await categories.create({ name: 'Cats' });
        const kept = await upload('kept', category.id);
        const trashed = await upload('trashed', category.id);
        await categories.update(category.id, { thumbnail: trashed } as never);
        await mediaItems.recycle(trashed.id);

        expect(await itemIDs(category.id)).toEqual([kept.id]);
        const [listed] = await categories.findAll();
        expect(listed.mediaItems.map((i) => i.id)).toEqual([kept.id]);
        expect(listed.thumbnail).toBeNull();
        expect(listed.mediaItems[0].categories[0].thumbnail).toBeNull();
        const [all] = await mediaItems.findAll();
        expect(all.id).toBe(kept.id);
        expect(all.categories[0].thumbnail).toBeNull();

        const [recycled] = await mediaItems.recycledMediaItems();
        expect(recycled.id).toBe(trashed.id);
        expect(recycled.categories.map((c) => c.id)).toEqual([category.id]);

        await mediaItems.unRecycle(trashed.id);
        expect((await itemIDs(category.id)).sort()).toEqual(
            [kept.id, trashed.id].sort(),
        );
        expect((await categories.findOne(category.id))!.thumbnail?.id).toBe(
            trashed.id,
        );
    });

    it('finds out the type of a file that is sent without one', async () => {
        const path = join(root, 'typeless');
        await writeFile(path, PNG);
        const result = await mediaItems.create({
            file: {
                path,
                originalname: 'typeless.png',
                mimetype: 'application/octet-stream',
            },
            deleteOnFail: true,
        });
        expect(result).toMatchObject({
            result: 'success',
            mediaItem: { mediaType: 'image/png', extension: 'png' },
        });
    });

    it('keeps recycled items in a category when its tags change', async () => {
        const category = await categories.create({ name: 'Cats' });
        const item = await upload('a', category.id);
        const tag = await dataSource
            .getRepository(CategoryTag)
            .save({ name: 'Tag', colour: '#ffffff' });
        await mediaItems.recycle(item.id);

        const tagged = await categories.addTag(category.id, { tagID: tag.id });
        expect(tagged!.tags.map((t) => t.id)).toEqual([tag.id]);
        const untagged = await categories.removeTag(category.id, tag.id);
        expect(untagged!.tags).toEqual([]);

        await mediaItems.unRecycle(item.id);
        expect(await itemIDs(category.id)).toEqual([item.id]);
    });

    it('restores a recycled item when its file is uploaded again', async () => {
        const first = await categories.create({ name: 'First' });
        const second = await categories.create({ name: 'Second' });
        const item = await upload('same', first.id);

        for (const category of [first, second]) {
            await mediaItems.recycle(item.id);
            const restored = await upload('same', category.id);
            expect(restored.id).toBe(item.id);
            expect(restored.recycledAt).toBeNull();
        }

        expect(await itemIDs(first.id)).toEqual([item.id]);
        expect(await itemIDs(second.id)).toEqual([item.id]);
        await expect(upload('same')).rejects.toThrow('duplicate');
    });

    it('only deletes trash that is older than the retention setting', async () => {
        const kept = await upload('kept');
        const recent = await upload('recent');
        const old = await upload('old');
        const repository = dataSource.getRepository(MediaItem);
        await repository.update(recent.id, {
            recycledAt: new Date(Date.now() - 29 * DAY),
        });
        await repository.update(old.id, {
            recycledAt: new Date(Date.now() - 31 * DAY),
        });

        config.TRASH_RETENTION_DAYS = 0;
        expect(await jobs.deleteExpiredTrash()).toEqual({ count: 0 });

        config.TRASH_RETENTION_DAYS = 30;
        expect(await jobs.deleteExpiredTrash()).toEqual({ count: 1 });
        const remaining = await repository.find();
        expect(remaining.map((i) => i.id).sort()).toEqual(
            [kept.id, recent.id].sort(),
        );
        expect(await exists(itemPath(old))).toBe(false);
        expect(await exists(itemPath(recent))).toBe(true);
    });
});
