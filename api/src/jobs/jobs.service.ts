import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Cron, CronExpression } from '@nestjs/schedule';
import { InjectRepository } from '@nestjs/typeorm';
import { access, readdir, rm, unlink } from 'node:fs/promises';
import { join } from 'node:path';
import { MediaItem } from 'src/media-item/entities/media-item.entity';
import { In, LessThan, Repository } from 'typeorm';

/**
 * If a larger share than this looks orphaned, the upload directory or database
 * is probably missing or wrong, so cleanup must not delete anything.
 */
const MAX_ORPHAN_RATIO = 0.2;

@Injectable()
export class JobsService {
    private readonly logger = new Logger(JobsService.name);

    constructor(
        @InjectRepository(MediaItem)
        private readonly mediaItemRepository: Repository<MediaItem>,
        private configService: ConfigService,
    ) {}

    @Cron(CronExpression.EVERY_DAY_AT_6AM)
    async handleScheduledTrashCleanup() {
        await this.deleteExpiredTrash();
    }

    @Cron(CronExpression.EVERY_DAY_AT_7AM)
    async handleScheduledOrphanCleanup() {
        this.logger.log('Running scheduled scan for orphaned media items...');
        await this.cleanupOrphanedMediaItems();
    }

    @Cron(CronExpression.EVERY_DAY_AT_8AM)
    async handleScheduledOrphanFileCleanup() {
        this.logger.log('Running scheduled scan for orphaned files...');
        await this.cleanupOrphanedFiles();
    }

    /**
     * Fully deletes media items that have been in the trash for longer than
     * TRASH_RETENTION_DAYS. Does nothing when that is 0.
     */
    async deleteExpiredTrash(): Promise<{ count: number }> {
        const days = this.configService.get<number>('TRASH_RETENTION_DAYS')!;
        if (!(days > 0)) return { count: 0 };

        const expiry = LessThan(new Date(Date.now() - days * 86_400_000));
        const expiredItems = await this.mediaItemRepository.find({
            select: { id: true, extension: true },
            where: { recycledAt: expiry },
        });

        let count = 0;
        for (const { id, extension } of expiredItems) {
            // Check the date again, in case the item has just been restored.
            const { affected } = await this.mediaItemRepository.delete({
                id,
                recycledAt: expiry,
            });
            if (!affected) continue;

            await this.removeFileAndRemnants(`${id}.${extension}`);
            count++;
        }

        this.logger.log(
            `Deleted ${count} media items that were in the trash for over ${days} days.`,
        );
        return { count };
    }

    /**
     * Scans the database for media items whose files no longer exist on disk
     * and removed the orphaned records.
     */
    async cleanupOrphanedMediaItems(): Promise<{ count: number }> {
        this.logger.log('Starting scan for orphaned media items.');

        const allItems = await this.mediaItemRepository.find({
            select: { id: true, extension: true },
        });
        if (allItems.length < 1) {
            this.logger.log('No media items in the database to scan.');
            return { count: 0 };
        }

        const uploadedFiles = await this.listUploadedFiles();
        if (!uploadedFiles) return { count: 0 };

        const existingFiles = new Set(uploadedFiles);
        const orphanedIDs: string[] = [];
        for (const item of allItems) {
            if (!existingFiles.has(`${item.id}.${item.extension}`)) {
                this.logger.warn(`Orphan detected: ${item.id}`);
                orphanedIDs.push(item.id);
            }
        }

        if (orphanedIDs.length < 1) {
            this.logger.log(`No orphaned records found.`);
            return { count: 0 };
        }

        if (orphanedIDs.length / allItems.length > MAX_ORPHAN_RATIO) {
            this.logger.error(
                `${orphanedIDs.length} of ${allItems.length} media items have no file. Skipping cleanup, check that the upload directory is mounted correctly.`,
            );
            return { count: 0 };
        }

        this.logger.log(
            `Found ${orphanedIDs.length} orphaned records. Deleting...`,
        );
        await this.mediaItemRepository.delete({ id: In(orphanedIDs) });
        this.logger.log(`Orphaned records deleted successfully.`);
        return { count: orphanedIDs.length };
    }

    /**
     * Scans the files for items that no longer exist in the media items database
     * and removed the orphaned files/remnants (HLS/thumbnails/etc).
     */
    async cleanupOrphanedFiles(): Promise<{ count: number }> {
        this.logger.log('Starting scan for orphaned files on disk.');

        // List files before loading records, so that an item uploaded in between
        // isn't mistaken for an orphan.
        const uploadedFiles = await this.listUploadedFiles();
        if (!uploadedFiles) return { count: 0 };

        const allItems = await this.mediaItemRepository.find({
            select: { id: true, extension: true },
        });
        const knownPaths = new Set(
            allItems.map((i) => `${i.id}.${i.extension}`),
        );

        const orphanedFiles = uploadedFiles.filter(
            (name) => !knownPaths.has(name),
        );

        if (orphanedFiles.length < 1) {
            this.logger.log('No orphaned files found.');
            return { count: 0 };
        }

        if (orphanedFiles.length / uploadedFiles.length > MAX_ORPHAN_RATIO) {
            this.logger.error(
                `${orphanedFiles.length} of ${uploadedFiles.length} uploaded files have no media item. Skipping cleanup, check that the database is intact.`,
            );
            return { count: 0 };
        }

        this.logger.warn(
            `Found ${orphanedFiles.length} orphaned files to delete.`,
        );
        for (const filePath of orphanedFiles) {
            await this.removeFileAndRemnants(filePath);
        }

        return { count: orphanedFiles.length };
    }

    async removeFileAndRemnants(filePath: string) {
        try {
            await unlink(
                join(this.configService.get('UPLOAD_DIRECTORY')!, filePath),
            );
            this.logger.log(`Deleted orphan: ${filePath}`);

            const id = filePath.split('.')[0];

            this.logger.log(`Checking for thumbnail for: ${filePath}`);
            const thumbnailPath = join(
                this.configService.get('UPLOAD_DIRECTORY')!,
                'thumbnails',
                `${id}.png`,
            );
            const thumbnailExists = await this.accessFileOrDir(thumbnailPath);
            if (thumbnailExists) {
                await unlink(thumbnailPath);
                this.logger.log(`Deleted orphan thumbnail: ${thumbnailPath}`);
            }

            this.logger.log(`Checking for HLS directory for: ${filePath}`);
            const hlsDirectory = join(
                this.configService.get('UPLOAD_DIRECTORY')!,
                'hls',
                id,
            );
            const hlsExists = await this.accessFileOrDir(hlsDirectory);
            if (hlsExists) {
                await rm(hlsDirectory, { recursive: true, force: true });
                this.logger.log(
                    `Deleted orphan HLS directory: ${hlsDirectory}`,
                );
            }
        } catch (e) {
            this.logger.log(`Failed to delete orphan ${filePath}:`, e);
        }
    }

    /**
     * Lists the files directly inside the upload directory, or returns null if
     * it can't be read.
     */
    private async listUploadedFiles(): Promise<string[] | null> {
        const uploadDirectory =
            this.configService.get<string>('UPLOAD_DIRECTORY')!;
        try {
            const entries = await readdir(uploadDirectory, {
                withFileTypes: true,
            });
            return entries.filter((e) => !e.isDirectory()).map((e) => e.name);
        } catch (e) {
            this.logger.error(
                `Unable to read upload directory ${uploadDirectory}, skipping cleanup: ${e}`,
            );
            return null;
        }
    }

    private async accessFileOrDir(path: string) {
        try {
            await access(path);
            return true;
        } catch (_) {
            return false;
        }
    }
}
