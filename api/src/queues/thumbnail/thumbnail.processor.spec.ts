import { ConfigService } from '@nestjs/config';
import { Job } from 'bullmq';
import { mkdir, mkdtemp, readdir, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import sharp from 'sharp';
import { Category } from 'src/category/entities/category.entity';
import { dataSourceOptions } from 'src/data-source';
import { MediaItem } from 'src/media-item/entities/media-item.entity';
import { MediaItemService } from 'src/media-item/media-item.service';
import { DataSource, Repository } from 'typeorm';
import { ThumbnailProcessor } from './thumbnail.processor';

describe('image thumbnails', () => {
    let uploadDirectory: string;
    let dataSource: DataSource;
    let items: Repository<MediaItem>;
    let processor: ThumbnailProcessor;
    let service: MediaItemService;
    let addBulk: jest.Mock;

    beforeEach(async () => {
        uploadDirectory = await mkdtemp(join(tmpdir(), 'ism-thumbnails-'));
        dataSource = new DataSource(dataSourceOptions(':memory:'));
        await dataSource.initialize();
        items = dataSource.getRepository(MediaItem);
        const config = { get: () => uploadDirectory } as unknown;
        processor = new ThumbnailProcessor(config as ConfigService, items);
        addBulk = jest.fn().mockResolvedValue([]);
        service = new MediaItemService(
            items,
            dataSource.getRepository(Category),
            {} as never,
            { addBulk } as never,
            config as ConfigService,
            {} as never,
        );
        jest.spyOn(service['logger'], 'log').mockImplementation();
    });

    afterEach(async () => {
        await dataSource.destroy();
        await rm(uploadDirectory, { recursive: true, force: true });
    });

    const save = (id: string, extension: string, mediaType: string) =>
        items.save({
            id,
            fileName: id,
            contentHash: id,
            mediaType,
            extension,
            size: 1,
        });

    const process = (id: string) => processor.process({ data: { id } } as Job);

    const image = (width: number, height: number) =>
        sharp({ create: { width, height, channels: 4, background: '#f008' } });

    const thumbnails = () =>
        readdir(join(uploadDirectory, 'thumbnails')).catch(() => []);

    const metadata = (id: string) =>
        sharp(join(uploadDirectory, 'thumbnails', `${id}.webp`)).metadata();

    it('makes a large image smaller and saves the path', async () => {
        await image(2000, 1000).png().toFile(join(uploadDirectory, 'big.png'));
        await save('big', 'png', 'image/png');

        expect(await process('big')).toBe(true);
        expect(await metadata('big')).toMatchObject({
            format: 'webp',
            width: 1280,
            height: 640,
            hasAlpha: true,
        });
        expect((await items.findOneByOrFail({ id: 'big' })).thumbnailPath).toBe(
            'thumbnails/big.webp',
        );
    });

    it('does not enlarge a small image', async () => {
        await image(40, 30).png().toFile(join(uploadDirectory, 'small.png'));
        await save('small', 'png', 'image/png');

        await process('small');
        expect(await metadata('small')).toMatchObject({
            width: 40,
            height: 30,
        });
    });

    it('turns a photo upright', async () => {
        await image(2000, 1000)
            .withMetadata({ orientation: 6 })
            .jpeg()
            .toFile(join(uploadDirectory, 'photo.jpg'));
        await save('photo', 'jpg', 'image/jpeg');

        await process('photo');
        const result = await metadata('photo');
        expect(result).toMatchObject({ width: 640, height: 1280 });
        expect(result.orientation).toBeUndefined();
    });

    it('leaves nothing behind for a broken image', async () => {
        await writeFile(join(uploadDirectory, 'broken.jpg'), 'not an image');
        await save('broken', 'jpg', 'image/jpeg');

        await expect(process('broken')).rejects.toThrow();
        expect(await thumbnails()).toEqual([]);
        expect(
            (await items.findOneByOrFail({ id: 'broken' })).thumbnailPath,
        ).toBeNull();
    });

    it('leaves nothing behind for a deleted item', async () => {
        expect(await process('gone')).toBe(false);

        await image(10, 10).png().toFile(join(uploadDirectory, 'late.png'));
        const item = await save('late', 'png', 'image/png');
        await items.delete('late');
        // Deleted after the job looked it up.
        jest.spyOn(items, 'findOneBy').mockResolvedValue(item);
        expect(await process('late')).toBe(false);
        expect(await thumbnails()).toEqual([]);
    });

    it('queues only existing images without a thumbnail file', async () => {
        await mkdir(join(uploadDirectory, 'thumbnails'));
        await writeFile(join(uploadDirectory, 'thumbnails', 'done.webp'), '');
        for (const id of ['done', 'lost', 'new']) {
            await save(id, 'jpg', 'image/jpeg');
        }
        await save('gif', 'gif', 'image/gif');
        await save('video', 'mp4', 'video/mp4');
        for (const id of ['done', 'lost']) {
            await items.update(id, { thumbnailPath: `thumbnails/${id}.webp` });
        }

        await service.queueMissingThumbnails();
        expect(addBulk).toHaveBeenCalledTimes(1);
        const jobs = addBulk.mock.calls[0][0] as { data: { id: string } }[];
        expect(jobs.map((job) => job.data.id).sort()).toEqual(['lost', 'new']);

        addBulk.mockClear();
        await items.delete(['lost', 'new']);
        await service.queueMissingThumbnails();
        expect(addBulk).not.toHaveBeenCalled();
    });

    it('queues a thumbnail for an uploaded image', async () => {
        const path = join(uploadDirectory, 'temp.png');
        await image(20, 20).png().toFile(path);
        const result = await service.create({
            file: { path, originalname: 'a.png', mimetype: 'image/png' },
            deleteOnFail: true,
        });
        if (result.result !== 'success') throw new Error(result.result);
        expect(addBulk.mock.calls[0][0]).toMatchObject([
            { name: 'thumbnail', data: { id: result.mediaItem.id } },
        ]);
    });
});
