import { Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createHash, randomUUID } from 'node:crypto';
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import sharp from 'sharp';
import { CategoryTag } from 'src/category-tag/entities/category-tag.entity';
import { CategoryService } from 'src/category/category.service';
import { Category } from 'src/category/entities/category.entity';
import { dataSourceOptions } from 'src/data-source';
import { JobsService } from 'src/jobs/jobs.service';
import { MediaItem } from 'src/media-item/entities/media-item.entity';
import { MediaItemService } from 'src/media-item/media-item.service';
import { DataSource } from 'typeorm';
import { DuplicatesService } from './duplicates.service';
import { ImageFingerprint } from './entities/image-fingerprint.entity';
import { FingerprintService } from './fingerprint.service';

const WIDTH = 640;
const HEIGHT = 480;

/** Makes a detailed picture. Every seed gives a completely different one. */
async function picture(seed: number): Promise<sharp.Sharp> {
    const noise = createHash('shake256', { outputLength: 12 * 9 * 3 })
        .update(`${seed}`)
        .digest();
    const pixels = await sharp(noise, {
        raw: { width: 12, height: 9, channels: 3 },
    })
        .resize(WIDTH, HEIGHT, { fit: 'fill' })
        .raw()
        .toBuffer();
    return sharp(pixels, {
        raw: { width: WIDTH, height: HEIGHT, channels: 3 },
    });
}

/** Makes a white page with lines of black words. */
function page(seed: number): sharp.Sharp {
    const lengths = createHash('shake256', { outputLength: 400 })
        .update(`${seed}`)
        .digest();
    let words = '';
    let i = 0;
    for (let y = 40; y < 760; y += 18) {
        for (let x = 40; x < 540;) {
            const width = 10 + (lengths[i++ % 400] % 60);
            words += `<rect x="${x}" y="${y}" width="${width}" height="8"/>`;
            x += width + 7;
        }
    }
    return sharp(
        Buffer.from(
            `<svg xmlns="http://www.w3.org/2000/svg" width="600" height="800"><rect width="600" height="800" fill="#fff"/>${words}</svg>`,
        ),
    );
}

const plain = (background: string) =>
    sharp({ create: { width: 300, height: 200, channels: 3, background } });

describe('Duplicates', () => {
    let root: string;
    let dataSource: DataSource;
    let configService: ConfigService;
    let categories: CategoryService;
    let mediaItems: MediaItemService;
    let fingerprints: FingerprintService;
    let duplicates: DuplicatesService;

    async function upload(
        name: string,
        image: sharp.Sharp | Buffer,
        categoryID?: string,
    ) {
        const path = join(root, name);
        await writeFile(
            path,
            Buffer.isBuffer(image) ? image : await image.toBuffer(),
        );
        const result = await mediaItems.create({
            file: {
                path,
                originalname: name,
                mimetype: `image/${name.split('.')[1].replace('jpg', 'jpeg')}`,
            },
            categoryID,
            deleteOnFail: true,
        });
        if (result.result !== 'success') throw new Error(result.result);
        return result.mediaItem;
    }

    /** The file names in each group. */
    async function groups() {
        await fingerprints.run();
        const { groups, total, pending } = await duplicates.findGroups();
        expect(total).toBe(groups.length);
        expect(pending).toBe(0);
        return groups.map((g) => g.images.map((i) => i.item.fileName));
    }

    beforeEach(async () => {
        Logger.overrideLogger(false);
        root = await mkdtemp(join(tmpdir(), 'ism-duplicates-'));
        await mkdir(join(root, 'upload'));

        dataSource = new DataSource(dataSourceOptions(':memory:'));
        await dataSource.initialize();

        configService = {
            get: () => join(root, 'upload'),
        } as unknown as ConfigService;
        const itemRepository = dataSource.getRepository(MediaItem);
        const categoryRepository = dataSource.getRepository(Category);
        const queue = { add: jest.fn() } as never;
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
            new JobsService(itemRepository, configService),
        );
        fingerprints = new FingerprintService(dataSource, configService);
        duplicates = new DuplicatesService(dataSource, fingerprints);
    });

    afterEach(async () => {
        await fingerprints.onApplicationShutdown();
        await dataSource.destroy();
        await rm(root, { recursive: true, force: true });
    });

    it('groups resized, recompressed and cropped copies', async () => {
        const category = await categories.create({ name: 'Cats' });
        const original = await picture(1);
        await upload(
            'small.webp',
            original.clone().resize(200).webp({ quality: 60 }),
            category.id,
        );
        await upload('original.png', original.clone().png());
        await upload('bad.jpg', original.clone().jpeg({ quality: 20 }));
        await upload(
            'cropped.jpg',
            original
                .clone()
                .extract({ left: 13, top: 10, width: 614, height: 460 })
                .jpeg(),
        );
        await upload('other.png', (await picture(2)).png());
        await upload('another.jpg', (await picture(3)).jpeg());

        const [group, ...rest] = await groups();
        expect(rest).toEqual([]);
        expect(group[0]).toBe('original.png');
        expect([...group].sort()).toEqual([
            'bad.jpg',
            'cropped.jpg',
            'original.png',
            'small.webp',
        ]);

        const { images } = (await duplicates.findGroups()).groups[0];
        expect(images[0]).toMatchObject({ width: WIDTH, height: HEIGHT });
        const small = images.find((i) => i.item.fileName === 'small.webp')!;
        expect(small).toMatchObject({ width: 200, height: 150 });
        expect(small.item.categories.map((c) => c.name)).toEqual(['Cats']);
    });

    it('groups finely striped images in other sizes and formats', async () => {
        const svg = Buffer.from(
            `<svg xmlns="http://www.w3.org/2000/svg" width="2400" height="1800"><pattern id="p" width="16" height="16" patternUnits="userSpaceOnUse"><rect width="8" height="16" fill="#fff"/></pattern><rect width="2400" height="1800" fill="#357"/><circle cx="700" cy="600" r="500" fill="#e95"/><rect x="1400" y="900" width="700" height="700" fill="#122"/><rect width="1200" height="1800" fill="url(#p)"/></svg>`,
        );
        await upload('original.png', sharp(svg).png());
        await upload('smaller.jpg', sharp(svg).resize(1600).jpeg());

        expect(await groups()).toEqual([['original.png', 'smaller.jpg']]);
    });

    it('turns images the way they are shown', async () => {
        const original = await picture(1);
        const turned = await original.clone().rotate(270).png().toBuffer();
        await upload('upright.png', original.clone().png());
        await upload(
            'sideways.jpg',
            sharp(turned).withMetadata({ orientation: 6 }).jpeg(),
        );

        expect(await groups()).toHaveLength(1);
        const { images } = (await duplicates.findGroups()).groups[0];
        for (const image of images) {
            expect(image).toMatchObject({ width: WIDTH, height: HEIGHT });
        }
    });

    it('does not group different images that have a lot in common', async () => {
        for (let i = 0; i < 6; i++) {
            await upload(`page${i}.png`, page(i).png());
        }

        const caption = (x: number, height: number) =>
            Buffer.from(
                `<svg xmlns="http://www.w3.org/2000/svg" width="${WIDTH}" height="${HEIGHT}"><rect x="${x}" y="400" width="280" height="${height}" fill="#fff"/></svg>`,
            );
        for (const height of [70, 30]) {
            for (const x of [20, 340]) {
                const image = (await picture(height)).composite([
                    { input: caption(x, height) },
                ]);
                await upload(`caption${height}-${x}.png`, image.png());
            }
        }

        const colourful = await picture(2);
        await upload('colour.png', colourful.clone().png());
        await upload('grey.png', colourful.clone().greyscale().png());

        expect(await groups()).toEqual([]);
    });

    it('leaves out plain and animated images, and videos', async () => {
        await upload('black.png', plain('#000').png());
        await upload('black.jpg', plain('#000').jpeg());
        await upload('white.png', plain('#fff').png());
        await upload('grey.png', plain('#888').png());
        await upload('nearly-grey.png', plain('#8a8886').png());

        for (const [i, colour] of ['#fff', '#cef'].entries()) {
            const sky = Buffer.from(
                `<svg xmlns="http://www.w3.org/2000/svg" width="300" height="200"><linearGradient id="g" x2="0" y2="1"><stop stop-color="#48c"/><stop offset="1" stop-color="${colour}"/></linearGradient><rect width="300" height="200" fill="url(#g)"/></svg>`,
            );
            await upload(`sky${i}.png`, sharp(sky).png());
        }

        const [first, second, third] = await Promise.all(
            [1, 2, 3].map(async (seed) =>
                (await picture(seed)).resize(100, 75).png().toBuffer(),
            ),
        );
        for (const [i, last] of [second, third].entries()) {
            const frames = sharp([first, last], { join: { animated: true } });
            await upload(`animated${i}.gif`, frames.gif());
        }

        await dataSource.getRepository(MediaItem).save({
            id: randomUUID(),
            fileName: 'video.mp4',
            contentHash: 'video',
            mediaType: 'video/mp4',
            extension: 'mp4',
            size: 1,
        });

        expect(await groups()).toEqual([]);
        const rows = await dataSource.getRepository(ImageFingerprint).find();
        expect(rows).toHaveLength(9);
        expect(rows.every((row) => row.hash === null)).toBe(true);
    });

    it('ignores trashed images until they are restored', async () => {
        const original = await picture(1);
        await upload('a.png', original.clone().png());
        const copy = await upload('b.jpg', original.clone().jpeg());
        expect(await groups()).toEqual([['a.png', 'b.jpg']]);

        await mediaItems.recycle(copy.id);
        expect(await groups()).toEqual([]);

        await mediaItems.unRecycle(copy.id);
        expect(await groups()).toEqual([['a.png', 'b.jpg']]);

        await mediaItems.remove(copy.id);
        expect(await groups()).toEqual([]);
        expect(await dataSource.getRepository(ImageFingerprint).count()).toBe(
            1,
        );
    });

    it('remembers which images are not duplicates', async () => {
        const original = await picture(1);
        const a = await upload('a.png', original.clone().png());
        const b = await upload('b.jpg', original.clone().jpeg());
        await expect(duplicates.dismiss([a.id, randomUUID()])).rejects.toThrow(
            'No item.',
        );

        const { id } = await duplicates.dismiss([a.id, b.id, b.id]);
        expect(await groups()).toEqual([]);

        // A new copy is shown with the best of them, but not with both.
        const small = original.clone().resize(200).jpeg();
        const c = await upload('c.jpg', small);
        expect(await groups()).toEqual([['a.png', 'c.jpg']]);
        await mediaItems.remove(c.id);

        await duplicates.undoDismiss(id);
        expect(await groups()).toEqual([['a.png', 'b.jpg']]);
        await expect(duplicates.undoDismiss(id)).rejects.toThrow(
            'No dismissal.',
        );
    });

    it('catches up on images that are already on the server', async () => {
        dataSource.subscribers.length = 0;
        const original = await picture(1);
        await upload('a.png', original.clone().png());
        await upload('b.jpg', original.clone().jpeg());
        await upload('broken.png', (await picture(2)).png());
        await upload('missing.png', (await picture(3)).png());

        const repository = dataSource.getRepository(MediaItem);
        const file = async (fileName: string) => {
            const item = await repository.findOneByOrFail({ fileName });
            return join(root, 'upload', `${item.id}.${item.extension}`);
        };
        await writeFile(await file('broken.png'), 'not an image');
        await rm(await file('missing.png'));
        expect((await duplicates.findGroups()).pending).toBe(4);

        fingerprints.onApplicationBootstrap();
        expect(await groups()).toEqual([['a.png', 'b.jpg']]);
        // The missing one is tried again next time, in case the file is back.
        expect(await dataSource.getRepository(ImageFingerprint).count()).toBe(
            3,
        );
    });

    it('returns the newest groups first, in pages', async () => {
        const repository = dataSource.getRepository(MediaItem);
        for (const seed of [1, 2, 3]) {
            const original = await picture(seed);
            await upload(`${seed}.png`, original.clone().png());
            const copy = await upload(`${seed}.jpg`, original.clone().jpeg());
            await repository.update(copy.id, {
                createdAt: new Date(Date.UTC(2030, 0, seed)),
            });
        }
        await fingerprints.run();

        const first = await duplicates.findGroups(0, 2);
        expect(first.total).toBe(3);
        const names = (result: typeof first) =>
            result.groups.map((g) => g.images[0].item.fileName);
        expect(names(first)).toEqual(['3.png', '2.png']);
        expect(names(await duplicates.findGroups(2, 2))).toEqual(['1.png']);
    });
});
