import { NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { validate } from 'class-validator';
import { Category } from 'src/category/entities/category.entity';
import { dataSourceOptions } from 'src/data-source';
import { DataSource, Repository } from 'typeorm';
import { PlaybackDto } from './dto/playback.dto';
import { MediaItem } from './entities/media-item.entity';
import { MediaItemService } from './media-item.service';
import { MediaSort } from './media-page';
import { isUnfinished } from './playback';
import { CONTINUE_WATCHING } from './shuffle';

describe('Playback', () => {
    let dataSource: DataSource;
    let items: Repository<MediaItem>;
    let service: MediaItemService;
    let config: Record<string, unknown>;

    beforeEach(async () => {
        dataSource = new DataSource(dataSourceOptions(':memory:'));
        await dataSource.initialize();
        items = dataSource.getRepository(MediaItem);
        config = { SHOW_CONTINUE_WATCHING: true };
        service = new MediaItemService(
            items,
            dataSource.getRepository(Category),
            {} as never,
            {} as never,
            { get: (key: string) => config[key] } as unknown as ConfigService,
            {} as never,
        );
        for (const id of ['a', 'b', 'c', 'd']) {
            await items.save({
                id,
                fileName: id,
                contentHash: id,
                mediaType: 'video/mp4',
                extension: 'mp4',
                size: 1,
            });
        }
    });

    afterEach(() => dataSource.destroy());

    /** Saves a position at a time that is different for each call. */
    async function play(id: string, position: number, duration = 1000) {
        await new Promise((resolve) => setTimeout(resolve, 3));
        return service.setPlayback(id, { position, duration });
    }

    async function watching() {
        const ids: string[] = [];
        let cursor: string | undefined;
        do {
            const page = await service.page({
                category: CONTINUE_WATCHING,
                // Has no effect here.
                sort: MediaSort.Name,
                limit: 2,
                cursor,
            });
            ids.push(...page.items.map((i) => i.id));
            cursor = page.nextCursor ?? undefined;
        } while (cursor);
        return ids.join(' ');
    }

    it.each([
        [15, 120, true],
        [14, 120, false],
        [60, 119, false],
        [113, 120, true],
        [114, 120, false],
        [3569, 3600, true],
        [3570, 3600, false],
        [3600, 3600, false],
    ])('%i of %i seconds: %s', (position, duration, expected) => {
        expect(isUnfinished(position, duration)).toBe(expected);
    });

    it('lists unfinished videos, the last played first', async () => {
        await play('a', 100);
        await play('b', 200);
        await play('c', 300);
        expect(await watching()).toBe('c b a');

        expect(await play('a', 400.5)).toMatchObject({
            playbackPosition: 400.5,
            playbackDuration: 1000,
        });
        expect(await watching()).toBe('a c b');

        await service.recycle('c');
        expect(await watching()).toBe('a b');
        await service.unRecycle('c');
        expect(await watching()).toBe('a c b');
    });

    it('can be hidden, which keeps the positions', async () => {
        await play('a', 100);
        config.SHOW_CONTINUE_WATCHING = false;
        expect(await watching()).toBe('');
        await play('b', 200);
        expect(await items.findOneByOrFail({ id: 'b' })).toMatchObject({
            playbackPosition: 200,
        });
        config.SHOW_CONTINUE_WATCHING = true;
        expect(await watching()).toBe('b a');
    });

    it('forgets videos that are finished or removed', async () => {
        await play('a', 100);
        await play('b', 100);
        await play('c', 100);
        expect(await play('a', 999)).toMatchObject({ playbackPosition: null });
        await service.clearPlayback('b');
        expect(await watching()).toBe('c');
        expect((await items.findOneByOrFail({ id: 'b' })).playedAt).toBeNull();
    });

    it('is not changed by saving an item that was read before', async () => {
        const before = await items.findOneByOrFail({ id: 'a' });
        await play('a', 100);
        await items.save(Object.assign(before, { views: 5 }));
        await service.incrementViews('a');
        expect(await items.findOneByOrFail({ id: 'a' })).toMatchObject({
            views: 6,
        });
    });

    it('does not accept unknown items or numbers that are none', async () => {
        await expect(play('unknown', 100)).rejects.toThrow(NotFoundException);
        await expect(service.clearPlayback('unknown')).rejects.toThrow(
            NotFoundException,
        );
        for (const position of [-1, NaN, Infinity, '5', undefined]) {
            const dto = Object.assign(new PlaybackDto(), {
                position,
                duration: 100,
            });
            expect(await validate(dto)).toHaveLength(1);
        }
    });
});
