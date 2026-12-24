import { ConfigService } from '@nestjs/config';
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { Category } from 'src/category/entities/category.entity';
import { dataSourceOptions } from 'src/data-source';
import { MediaItem } from 'src/media-item/entities/media-item.entity';
import { DataSource } from 'typeorm';
import { GeneratedFilesService } from './generated-files.service';
import { StatsService } from './stats.service';

describe('StatsService', () => {
    let root: string;
    let dataSource: DataSource;
    let service: StatsService;

    beforeEach(async () => {
        root = await mkdtemp(join(tmpdir(), 'ism-stats-'));
        dataSource = new DataSource(dataSourceOptions(':memory:'));
        await dataSource.initialize();
        const config = { get: () => root } as unknown as ConfigService;
        service = new StatsService(
            dataSource,
            config,
            new GeneratedFilesService(config),
        );
    });

    afterEach(async () => {
        await dataSource.destroy();
        await rm(root, { recursive: true, force: true });
    });

    async function addItem(
        id: string,
        mediaType: string,
        size: number,
        categories: string[] = [],
        recycled = false,
    ) {
        await dataSource.getRepository(MediaItem).save({
            id,
            fileName: id,
            contentHash: id,
            mediaType,
            extension: 'x',
            size,
            recycledAt: recycled ? new Date() : null,
            categories: categories.map((id) => ({ id })),
        });
    }

    async function addFile(path: string, size: number) {
        await mkdir(join(root, path, '..'), { recursive: true });
        await writeFile(join(root, path), Buffer.alloc(size));
    }

    it('has zeros for an empty library without files', async () => {
        const stats = await service.library();
        const none = { count: 0, size: 0 };
        expect(stats).toMatchObject({
            images: none,
            videos: none,
            trash: none,
            uncategorised: none,
            generatedSize: 0,
            totalSize: 0,
            categories: [],
        });
        expect(stats.diskFree).toBeGreaterThan(0);
    });

    it('adds up types, categories, the trash and generated files', async () => {
        await dataSource.getRepository(Category).save([
            { id: 'empty', name: 'Empty' },
            { id: 'cats', name: 'Cats' },
            { id: 'dogs', name: 'Dogs' },
        ]);
        await addItem('image', 'image/png', 10, ['cats', 'dogs']);
        await addItem('video', 'video/mp4', 100, ['dogs']);
        await addItem('loose', 'image/gif', 1);
        await addItem('trashed', 'video/mp4', 1000, ['cats'], true);
        await addFile('thumbnails/image.webp', 2);
        await addFile('thumbnails/video.png', 3);
        await addFile('hls/video/stream.m3u8', 4);
        await addFile('hls/video/stream0.ts', 90);
        await addFile('thumbnails/trashed.png', 5);
        await addFile('hls/trashed/stream0.ts', 900);

        expect(await service.library()).toMatchObject({
            images: { count: 2, size: 11 },
            videos: { count: 1, size: 100 },
            trash: { count: 1, size: 1905 },
            uncategorised: { count: 1, size: 1 },
            generatedSize: 99,
            totalSize: 2115,
            categories: [
                { id: 'dogs', name: 'Dogs', count: 2, size: 110 },
                { id: 'cats', name: 'Cats', count: 1, size: 10 },
                { id: 'empty', name: 'Empty', count: 0, size: 0 },
            ],
        });
    });

    it('notices streams that were added, extended and deleted', async () => {
        await addItem('video', 'video/mp4', 100);
        await addFile('hls/video/stream0.ts', 10);
        expect((await service.library()).generatedSize).toBe(10);
        expect((await service.library()).generatedSize).toBe(10);

        // The clock of some file systems is coarse.
        await new Promise((resolve) => setTimeout(resolve, 50));
        await addFile('hls/video/stream1.ts', 5);
        await addFile('hls/other/stream0.ts', 1);
        expect((await service.library()).generatedSize).toBe(16);

        await rm(join(root, 'hls', 'video'), { recursive: true });
        expect((await service.library()).generatedSize).toBe(1);
    });
});
