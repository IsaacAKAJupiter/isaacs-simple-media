import {
    BadRequestException,
    Injectable,
    Logger,
    NotFoundException,
    OnApplicationBootstrap,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectRepository } from '@nestjs/typeorm';
import { Queue } from 'bullmq';
import { fileTypeFromFile } from 'file-type';
import { createReadStream, move } from 'fs-extra';
import mime from 'mime';
import { createHash, randomUUID } from 'node:crypto';
import { readdir, stat, unlink } from 'node:fs/promises';
import { basename, extname, join } from 'node:path';
import { pipeline } from 'node:stream/promises';
import { Category } from 'src/category/entities/category.entity';
import { hideRecycled } from 'src/category/hide-recycled';
import { JobsService } from 'src/jobs/jobs.service';
import { In, IsNull, Not, Repository, SelectQueryBuilder } from 'typeorm';
import { MediaItem } from './entities/media-item.entity';
import { needsImageThumbnail } from './image-thumbnail';
import {
    InjectThumbnailQueue,
    InjectTranscodeQueue,
} from './inject-queue.decorator';
import {
    decodeCursor,
    DEFAULT_PAGE_SIZE,
    encodeCursor,
    LAST_PLAYED,
    MAX_PAGE_SIZE,
    MediaPageOptions,
    MediaSort,
    PagePosition,
    SORTS,
} from './media-page';
import { isUnfinished } from './playback';
import {
    ALL,
    CONTINUE_WATCHING,
    favouredShuffle,
    FAVOURITES,
    ShuffleMedia,
    ShuffleOptions,
    ShuffleOrder,
    UNCATEGORISED,
} from './shuffle';

@Injectable()
export class MediaItemService implements OnApplicationBootstrap {
    private readonly logger = new Logger(MediaItemService.name);

    constructor(
        @InjectRepository(MediaItem)
        private readonly mediaItemRepository: Repository<MediaItem>,
        @InjectRepository(Category)
        private readonly categoryRepository: Repository<Category>,
        @InjectTranscodeQueue() private readonly transcodeQueue: Queue,
        @InjectThumbnailQueue() private readonly thumbnailQueue: Queue,
        private configService: ConfigService,
        private jobService: JobsService,
    ) {}

    findOne(id: string): Promise<MediaItem | null> {
        return this.mediaItemRepository.findOne({
            where: { id },
            relations: {
                categories: {
                    thumbnail: true,
                },
            },
        });
    }

    uncategorisedMediaItems(): Promise<MediaItem[]> {
        return this.mediaItemRepository
            .createQueryBuilder('mediaItem')
            .leftJoin('mediaItem.categories', 'category')
            .where('category.id IS NULL')
            .andWhere('mediaItem.recycledAt IS NULL')
            .orderBy('mediaItem.views', 'DESC')
            .getMany();
    }

    /**
     * Returns some of the media in a category, the uncategorised media, the
     * favourites, the unfinished videos or all media.
     *
     * There are no unfinished videos when SHOW_CONTINUE_WATCHING is off, as the
     * apps hide the category when it is empty.
     */
    async page(options: MediaPageOptions) {
        if (
            options.category === CONTINUE_WATCHING &&
            !this.configService.get<boolean>('SHOW_CONTINUE_WATCHING')
        ) {
            return { items: [], total: 0, nextCursor: null };
        }
        const { value, direction } =
            options.category === CONTINUE_WATCHING
                ? LAST_PLAYED
                : SORTS[options.sort ?? MediaSort.MostViewed];
        const limit = Math.min(
            Math.max(options.limit ?? DEFAULT_PAGE_SIZE, 1),
            MAX_PAGE_SIZE,
        );

        const query = this.mediaItemRepository
            .createQueryBuilder('item')
            .where('item.recycled_at IS NULL');
        if (options.category === UNCATEGORISED) {
            query.andWhere(
                'item.id NOT IN (SELECT media_item_id FROM category_media_items)',
            );
        } else if (options.category === FAVOURITES) {
            query.andWhere('item.favourite = 1');
        } else if (options.category === CONTINUE_WATCHING) {
            query.andWhere('item.playback_position IS NOT NULL');
        } else if (options.category !== ALL) {
            const category = options.category ?? '';
            if (!(await this.categoryRepository.existsBy({ id: category }))) {
                throw new NotFoundException('No category.');
            }
            query.andWhere(
                'item.id IN (SELECT media_item_id FROM category_media_items WHERE category_id = :category)',
                { category },
            );
        }
        this.filterPage(query, options);
        const total = await query.getCount();

        if (options.cursor) {
            query.andWhere(
                `(${value}, item.created_at, item.id) ${direction === 'ASC' ? '>' : '<'} (:value, :createdAt, :id)`,
                decodeCursor(options.cursor),
            );
        }
        const rows = await query
            .select('item.id', 'id')
            .addSelect(value, 'value')
            .addSelect('item.created_at', 'createdAt')
            .orderBy('value', direction)
            .addOrderBy('createdAt', direction)
            .addOrderBy('id', direction)
            // One more than needed, to find out whether there is a next page.
            .limit(limit + 1)
            .getRawMany<PagePosition>();
        const pageRows = rows.slice(0, limit);

        const found = await this.mediaItemRepository.find({
            where: { id: In(pageRows.map((r) => r.id)) },
            relations: { categories: { thumbnail: true } },
        });
        const itemsByID = new Map(found.map((item) => [item.id, item]));
        const items = pageRows.flatMap((r) => itemsByID.get(r.id) ?? []);
        for (const item of items) item.categories.forEach(hideRecycled);

        return {
            items,
            total,
            nextCursor:
                rows.length > limit
                    ? encodeCursor(pageRows[pageRows.length - 1])
                    : null,
        };
    }

    private filterPage(
        query: SelectQueryBuilder<MediaItem>,
        { search, media, favourites, from, to }: MediaPageOptions,
    ) {
        const words = search?.split(/\s+/).filter(Boolean) ?? [];
        for (const [i, word] of words.entries()) {
            query.andWhere(`item.file_name LIKE :word${i} ESCAPE '\\'`, {
                [`word${i}`]: `%${word.replace(/[\\%_]/g, '\\$&')}%`,
            });
        }
        if (media) {
            const not = media === ShuffleMedia.Images ? 'NOT ' : '';
            query.andWhere(`item.media_type ${not}LIKE 'video/%'`);
        }
        if (favourites) query.andWhere('item.favourite = 1');
        // Saved dates have milliseconds or not, so this compares whole seconds.
        if (from) {
            query.andWhere('datetime(item.created_at) >= datetime(:from)', {
                from: from.toISOString(),
            });
        }
        if (to) {
            query.andWhere('datetime(item.created_at) < datetime(:to)', {
                to: to.toISOString(),
            });
        }
    }

    async favourites(): Promise<MediaItem[]> {
        const items = await this.mediaItemRepository.find({
            where: { favourite: true, recycledAt: IsNull() },
            relations: { categories: { thumbnail: true } },
            order: { views: 'DESC' },
        });
        for (const item of items) item.categories.forEach(hideRecycled);
        return items;
    }

    async setFavourite(id: string, favourite: boolean): Promise<void> {
        const { affected } = await this.mediaItemRepository.update(id, {
            favourite,
        });
        if (!affected) throw new NotFoundException('No item.');
    }

    /** Remembers how far a video was watched, or forgets it if it is finished. */
    async setPlayback(
        id: string,
        { position, duration }: { position: number; duration: number },
    ): Promise<MediaItem> {
        if (!isUnfinished(position, duration)) return this.clearPlayback(id);

        return this.updatePlayback(id, {
            playbackPosition: position,
            playbackDuration: duration,
            playedAt: new Date(),
        });
    }

    clearPlayback(id: string): Promise<MediaItem> {
        return this.updatePlayback(id, {
            playbackPosition: null,
            playbackDuration: null,
            playedAt: null,
        });
    }

    private async updatePlayback(
        id: string,
        playback: Pick<
            MediaItem,
            'playbackPosition' | 'playbackDuration' | 'playedAt'
        >,
    ) {
        await this.mediaItemRepository.update(id, playback);
        const item = await this.findOne(id);
        if (!item) throw new NotFoundException('No item.');
        return item;
    }

    async findAll(includeRecycled: boolean = false): Promise<MediaItem[]> {
        const items = await this.mediaItemRepository.find({
            where: includeRecycled ? {} : { recycledAt: IsNull() },
            relations: {
                categories: {
                    thumbnail: true,
                },
            },
        });
        for (const item of items) item.categories.forEach(hideRecycled);
        return items;
    }

    /**
     * Returns media in a random order. Media has to be in any of the included
     * categories or tags, if there are some, and in none of the excluded ones.
     */
    async shuffle(options: ShuffleOptions = {}): Promise<MediaItem[]> {
        const include = await this.categoryIDs(
            options.includeCategories,
            options.includeTags,
        );
        const exclude = await this.categoryIDs(
            options.excludeCategories,
            options.excludeTags,
        );
        const hasInclude =
            !!options.includeCategories?.length ||
            !!options.includeTags?.length;

        const items = (await this.findAll()).filter((item) => {
            if (options.favourites && !item.favourite) return false;

            const isVideo = item.mediaType.startsWith('video/');
            if (options.media === ShuffleMedia.Images && isVideo) return false;
            if (options.media === ShuffleMedia.Videos && !isVideo) return false;

            const ids = item.categories.map((c) => c.id);
            if (ids.length === 0) ids.push(UNCATEGORISED);
            if (ids.some((id) => exclude.has(id))) return false;
            return !hasInclude || ids.some((id) => include.has(id));
        });

        return favouredShuffle(items, (item) => {
            switch (options.order) {
                case ShuffleOrder.Newest:
                    return item.createdAt.getTime();
                case ShuffleOrder.LeastViewed:
                    return -item.views;
                case ShuffleOrder.MostViewed:
                    return item.views;
                default:
                    return 0;
            }
        });
    }

    /** The given category IDs plus those of all categories with the tags. */
    private async categoryIDs(categoryIDs: string[] = [], tags: number[] = []) {
        const tagged =
            tags.length > 0
                ? await this.categoryRepository.find({
                      select: { id: true },
                      where: { tags: { id: In(tags) } },
                  })
                : [];
        return new Set([...categoryIDs, ...tagged.map((c) => c.id)]);
    }

    async recycledMediaItems(): Promise<MediaItem[]> {
        const items = await this.mediaItemRepository.find({
            where: { recycledAt: Not(IsNull()) },
            relations: { categories: { thumbnail: true } },
            order: { recycledAt: 'DESC' },
        });
        for (const item of items) item.categories.forEach(hideRecycled);
        return items;
    }

    async remove(id: string) {
        const item = await this.mediaItemRepository.findOneBy({ id });
        if (!item) throw new NotFoundException();

        const filePath = `${item.id}.${item.extension}`;
        await this.mediaItemRepository.remove(item);
        await this.jobService.removeFileAndRemnants(filePath);
    }

    async addToCategory(id: string, categoryID: string) {
        const item = await this.mediaItemRepository.findOne({
            where: { id },
            relations: { categories: true },
        });
        if (!item) throw new NotFoundException('No item.');

        if (item.categories.findIndex((c) => c.id === categoryID) > -1) {
            throw new BadRequestException('Item already in category.');
        }

        const category = await this.categoryRepository.findOneBy({
            id: categoryID,
        });
        if (!category) throw new NotFoundException('No category.');

        item.categories.push(category);
        return this.mediaItemRepository.save(item);
    }

    async removeFromCategory(id: string, categoryID: string) {
        const item = await this.mediaItemRepository.findOne({
            where: { id },
            relations: { categories: true },
        });
        if (!item) throw new NotFoundException('No item.');

        const index = item.categories.findIndex((c) => c.id === categoryID);
        if (index === -1) {
            throw new BadRequestException('Item not in category.');
        }

        item.categories.splice(index, 1);
        return this.mediaItemRepository.save(item);
    }

    async incrementViews(id: string) {
        const item = await this.mediaItemRepository.findOneBy({ id });
        if (!item) throw new NotFoundException();

        item.views++;
        return this.mediaItemRepository.save(item);
    }

    async create<
        T extends { path: string; originalname: string; mimetype: string },
    >(options: {
        file: T;
        categoryID?: string;
        deleteOnFail: boolean;
    }): Promise<
        | {
              result: 'success';
              mediaItem: MediaItem;
          }
        | { result: 'duplicate' }
        | { result: 'unsupported' }
        | { result: 'error'; message: string }
    > {
        try {
            const fileType = await fileTypeFromFile(options.file.path);
            if (!fileType || !/^(image|video)/.test(fileType.mime)) {
                if (options.deleteOnFail) await unlink(options.file.path);
                return { result: 'unsupported' };
            }

            const sourceStream = createReadStream(options.file.path);
            const hashStream = createHash('sha256');
            await pipeline(sourceStream, hashStream);
            const contentHash = hashStream.digest('hex');

            const existingItem = await this.mediaItemRepository.findOneBy({
                contentHash,
            });
            if (existingItem?.recycledAt) {
                const mediaItem = await this.restoreFromUpload(
                    existingItem.id,
                    options.categoryID,
                );
                await unlink(options.file.path);
                return { result: 'success', mediaItem };
            }
            if (existingItem) {
                if (options.deleteOnFail) await unlink(options.file.path);
                return { result: 'duplicate' };
            }

            let size = 0;
            try {
                size = Math.round((await stat(options.file.path)).size);
            } catch (e) {
                if (options.deleteOnFail) await unlink(options.file.path);
                return {
                    result: 'error',
                    message: `Unable to find size of file with error: ${e}.`,
                };
            }

            const extension = (
                fileType.ext ??
                mime.getExtension(options.file.mimetype) ??
                extname(options.file.path)
            ).replace(/\./g, '');

            const uuid = randomUUID();
            const newPath = `${this.configService.get('UPLOAD_DIRECTORY')}/${uuid}.${extension}`;
            try {
                await move(options.file.path, newPath);
            } catch (e) {
                if (options.deleteOnFail) await unlink(options.file.path);
                return {
                    result: 'error',
                    message: `Unable to rename file with error: ${e}.`,
                };
            }

            const newMediaItem = this.mediaItemRepository.create({
                id: uuid,
                fileName: options.file.originalname,
                contentHash,
                // Apps can send a type that says nothing, such as octet-stream.
                mediaType: /^(image|video)\//.test(options.file.mimetype)
                    ? options.file.mimetype
                    : fileType.mime,
                extension,
                size,
            });
            const savedItem = await this.mediaItemRepository.save(newMediaItem);

            if (options.categoryID) {
                const category = await this.categoryRepository.findOne({
                    where: { id: options.categoryID },
                    relations: { mediaItems: true },
                });
                if (!category) {
                    if (options.deleteOnFail) await unlink(newPath);
                    await this.mediaItemRepository.delete(savedItem.id);
                    return {
                        result: 'error',
                        message: 'Failed to attach to category.',
                    };
                }

                category.mediaItems.push(savedItem);
                await this.categoryRepository.save(category);
            }

            if (
                savedItem.mediaType.startsWith('video/') ||
                savedItem.mediaType === 'image/gif'
            ) {
                await this.thumbnailQueue.add('thumbnail', savedItem);
                await this.transcodeQueue.add('transcode', savedItem);
            } else if (needsImageThumbnail(savedItem.mediaType)) {
                // Not waited for, as apps show the original until it is done.
                this.queueImageThumbnails([savedItem.id]).catch((e) =>
                    this.logger.error('Failed to queue a thumbnail:', e),
                );
            }

            return {
                result: 'success',
                mediaItem: savedItem,
            };
        } catch (e) {
            return {
                result: 'error',
                message: e instanceof Error ? e.message : `${e}`,
            };
        }
    }

    async recycle(id: string): Promise<MediaItem> {
        const mediaItem = await this.mediaItemRepository.findOneBy({ id });

        if (!mediaItem) {
            throw new NotFoundException(`MediaItem with ID "${id}" not found`);
        }

        mediaItem.recycledAt = new Date();
        return this.mediaItemRepository.save(mediaItem);
    }

    async unRecycle(id: string): Promise<MediaItem> {
        const mediaItem = await this.mediaItemRepository.findOneBy({ id });
        if (!mediaItem) {
            throw new NotFoundException(`MediaItem with ID "${id}" not found`);
        }

        mediaItem.recycledAt = null;
        return this.mediaItemRepository.save(mediaItem);
    }

    /**
     * Restores a recycled item because the same file was uploaded again, and adds
     * it to the category it was uploaded to.
     */
    private async restoreFromUpload(id: string, categoryID?: string) {
        const mediaItem = await this.unRecycle(id);
        if (!categoryID) return mediaItem;

        const alreadyInCategory = await this.mediaItemRepository.existsBy({
            id,
            categories: { id: categoryID },
        });
        if (!alreadyInCategory) await this.addToCategory(id, categoryID);
        return mediaItem;
    }

    async createFromFilePath(filePath: string) {
        return this.create({
            file: {
                path: filePath,
                originalname: basename(filePath),
                mimetype: mime.getType(filePath) || 'application/octet-stream',
            },
            deleteOnFail: false,
        });
    }

    async onApplicationBootstrap() {
        // Not waited for, so that it can't hold up the start.
        this.queueMissingThumbnails().catch((e) =>
            this.logger.error('Failed to queue missing thumbnails:', e),
        );

        try {
            const result = await this.queueExistingGifs();
            if (result) {
                console.log(`[Startup Migration] ${result.message}`);
            }
        } catch (error) {
            console.error(
                '[Startup Migration] Failed to queue existing GIFs:',
                error,
            );
        }
    }

    /** Queues thumbnails for images without one, or whose thumbnail is gone. */
    async queueMissingThumbnails() {
        const items = await this.mediaItemRepository.find({
            select: { id: true, mediaType: true, thumbnailPath: true },
        });
        const files = new Set(
            await readdir(
                join(this.configService.get('UPLOAD_DIRECTORY')!, 'thumbnails'),
            ).catch(() => []),
        );
        const missingIDs = items
            .filter(
                (i) =>
                    needsImageThumbnail(i.mediaType) &&
                    !(i.thumbnailPath && files.has(basename(i.thumbnailPath))),
            )
            .map((i) => i.id);
        if (missingIDs.length === 0) return;

        // A low priority, so that new uploads don't have to wait for these.
        await this.queueImageThumbnails(missingIDs, 10);
        this.logger.log(
            `Queued thumbnails for ${missingIDs.length} existing images.`,
        );
    }

    private async queueImageThumbnails(ids: string[], priority?: number) {
        await this.thumbnailQueue.addBulk(
            ids.map((id) => ({
                name: 'thumbnail',
                data: { id },
                opts: {
                    // Keeps an image from being queued twice. Finished jobs have
                    // to go, or it could never be queued again.
                    jobId: `thumbnail-${id}`,
                    removeOnComplete: true,
                    removeOnFail: true,
                    priority,
                },
            })),
        );
    }

    async queueExistingGifs() {
        const existingGifs = await this.mediaItemRepository.find({
            where: { mediaType: 'image/gif' },
        });
        if (existingGifs.length === 0) return;

        for (const gif of existingGifs) {
            await this.transcodeQueue.add('transcode', gif);
        }

        return {
            message: `Queued ${existingGifs.length} existing GIFs for transcoding.`,
        };
    }
}
