import {
    Injectable,
    Logger,
    OnApplicationBootstrap,
    OnApplicationShutdown,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectDataSource } from '@nestjs/typeorm';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { loadSharp } from 'src/load-sharp';
import { MediaItem } from 'src/media-item/entities/media-item.entity';
import {
    DataSource,
    EntitySubscriberInterface,
    In,
    InsertEvent,
    SelectQueryBuilder,
} from 'typeorm';
import { ImageFingerprint } from './entities/image-fingerprint.entity';
import { SimilarImages } from './entities/similar-images.entity';
import { HashIndex } from './hash-index';
import {
    fingerprintImage,
    FINGERPRINT_VERSION,
    FingerprintValues,
    UNREADABLE_IMAGE,
} from './image-fingerprint';
import { isSimilar } from './similarity';

const BATCH_SIZE = 100;

/** Keeps many copies of one image from being stored as millions of pairs. */
const MAX_SIMILAR_IMAGES = 200;

/**
 * Fingerprints images in the background, one at a time: new ones as they are
 * saved, and at start-up any that don't have a fingerprint yet. Each one is
 * compared with the images before it. What is left to do is worked out from the
 * database, so it carries on after a restart.
 */
@Injectable()
export class FingerprintService
    implements
        EntitySubscriberInterface<MediaItem>,
        OnApplicationBootstrap,
        OnApplicationShutdown
{
    private readonly logger = new Logger(FingerprintService.name);

    /** Images whose file couldn't be opened. Tried again after a restart. */
    private readonly missingIDs = new Set<string>();
    private hashIndex: Promise<HashIndex> | null = null;
    private running: Promise<void> | null = null;
    private runAgain = false;
    private stopped = false;

    constructor(
        @InjectDataSource() private readonly dataSource: DataSource,
        private readonly configService: ConfigService,
    ) {
        dataSource.subscribers.push(this);
    }

    listenTo() {
        return MediaItem;
    }

    afterInsert(event: InsertEvent<MediaItem>) {
        if (!event.entity.mediaType?.startsWith('image/')) return;
        // Wait for the save to finish, as this runs in the middle of it.
        setImmediate(() => void this.run());
    }

    onApplicationBootstrap() {
        void this.run();
    }

    async onApplicationShutdown() {
        this.stopped = true;
        await this.running;
    }

    /** Fingerprints every image that needs it. */
    run(): Promise<void> {
        this.runAgain = true;
        this.running ??= this.runUntilDone().finally(() => {
            this.running = null;
        });
        return this.running;
    }

    /** How many images still have to be fingerprinted. */
    async countPending(): Promise<number> {
        const count = await this.pendingImages().getCount();
        return Math.max(0, count - this.missingIDs.size);
    }

    private async runUntilDone() {
        try {
            while (this.runAgain && !this.stopped) {
                this.runAgain = false;
                await this.runOnce();
            }
        } catch (e) {
            if (!this.stopped) {
                this.logger.error(`Stopped fingerprinting images: ${e}`);
            }
        }
    }

    private async runOnce() {
        // Checked first, as every image would be saved as unreadable otherwise.
        try {
            await loadSharp();
        } catch (e) {
            this.logger.error(`Unable to look for duplicates: ${e}`);
            return;
        }

        let count = 0;
        let lastID = '';
        while (!this.stopped) {
            const items = await this.pendingImages()
                .andWhere('item.id > :lastID', { lastID })
                .orderBy('item.id')
                .take(BATCH_SIZE)
                .getMany();
            if (items.length === 0) break;

            for (const item of items) {
                if (this.stopped) return;
                lastID = item.id;
                if (this.missingIDs.has(item.id)) continue;
                if (await this.fingerprint(item)) count++;
            }
        }
        if (count > 0) this.logger.log(`Fingerprinted ${count} images.`);
    }

    private pendingImages(): SelectQueryBuilder<MediaItem> {
        return this.dataSource
            .getRepository(MediaItem)
            .createQueryBuilder('item')
            .select(['item.id', 'item.extension'])
            .leftJoin(
                ImageFingerprint,
                'fingerprint',
                'fingerprint.mediaItemID = item.id AND fingerprint.version = :version',
                { version: FINGERPRINT_VERSION },
            )
            .where("item.mediaType LIKE 'image/%'")
            .andWhere('fingerprint.mediaItemID IS NULL');
    }

    private async fingerprint({ id, extension }: MediaItem): Promise<boolean> {
        let file: Buffer;
        try {
            const directory =
                this.configService.get<string>('UPLOAD_DIRECTORY')!;
            file = await readFile(join(directory, `${id}.${extension}`));
        } catch (e) {
            this.logger.warn(`Unable to open image ${id}: ${e}`);
            this.missingIDs.add(id);
            return false;
        }

        let fingerprint = UNREADABLE_IMAGE;
        try {
            fingerprint = await fingerprintImage(file);
        } catch (e) {
            this.logger.warn(`Unable to fingerprint image ${id}: ${e}`);
        }

        try {
            // Saving the fingerprint last means this is done again if it stops
            // halfway.
            await this.saveSimilarImages(id, fingerprint);
            await this.dataSource.getRepository(ImageFingerprint).upsert(
                {
                    mediaItemID: id,
                    version: FINGERPRINT_VERSION,
                    ...fingerprint,
                },
                ['mediaItemID'],
            );
        } catch (e) {
            // The image may have been deleted in the meantime.
            const exists = await this.dataSource
                .getRepository(MediaItem)
                .existsBy({ id });
            if (exists) throw e;
            return false;
        }

        if (fingerprint.hash) {
            (await this.loadHashIndex()).add(id, fingerprint.hash);
        }
        return true;
    }

    /** Finds which of the images so far look like this one. */
    private async saveSimilarImages(
        id: string,
        { hash, signature }: FingerprintValues,
    ) {
        const repository = this.dataSource.getRepository(SimilarImages);
        await repository.delete({ imageID: id });
        await repository.delete({ similarID: id });
        if (!hash || !signature) return;

        const closeIDs = (await this.loadHashIndex()).findClose(hash);
        const similarIDs: string[] = [];
        for (let i = 0; i < closeIDs.length; i += BATCH_SIZE) {
            if (similarIDs.length >= MAX_SIMILAR_IMAGES) break;
            const others = await this.dataSource
                .getRepository(ImageFingerprint)
                .find({
                    select: { mediaItemID: true, signature: true },
                    where: {
                        mediaItemID: In(closeIDs.slice(i, i + BATCH_SIZE)),
                    },
                });
            for (const other of others) {
                if (other.signature && isSimilar(signature, other.signature)) {
                    similarIDs.push(other.mediaItemID);
                }
            }
        }
        if (similarIDs.length === 0) return;
        await repository.insert(
            similarIDs.map((similarID) => ({ imageID: id, similarID })),
        );
    }

    private loadHashIndex(): Promise<HashIndex> {
        this.hashIndex ??= this.dataSource
            .getRepository(ImageFingerprint)
            .find({
                select: { mediaItemID: true, hash: true },
                where: { version: FINGERPRINT_VERSION },
            })
            .then((rows) => {
                const index = new HashIndex();
                for (const { mediaItemID, hash } of rows) {
                    if (hash) index.add(mediaItemID, hash);
                }
                return index;
            });
        return this.hashIndex;
    }
}
