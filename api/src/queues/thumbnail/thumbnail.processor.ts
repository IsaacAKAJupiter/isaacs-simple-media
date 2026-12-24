import { Processor } from '@nestjs/bullmq';
import { Injectable, InternalServerErrorException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectRepository } from '@nestjs/typeorm';
import { Job } from 'bullmq';
import { mkdir, rm } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import { MediaItem } from 'src/media-item/entities/media-item.entity';
import {
    createImageThumbnail,
    imageThumbnailPath,
    needsImageThumbnail,
} from 'src/media-item/image-thumbnail';
import { Repository } from 'typeorm';
import { WorkerHostProcessor } from '../worker-host.process';

@Injectable()
@Processor('thumbnail')
export class ThumbnailProcessor extends WorkerHostProcessor {
    constructor(
        private configService: ConfigService,
        @InjectRepository(MediaItem)
        private readonly mediaItemRepository: Repository<MediaItem>,
    ) {
        super();
    }

    async process(job: Job, _token?: string): Promise<any> {
        // The item may have been deleted or transcoded since it was queued.
        const item = await this.mediaItemRepository.findOneBy({
            id: job.data.id,
        });
        if (!item) return false;

        const inputPath = join(
            this.configService.get('UPLOAD_DIRECTORY')!,
            `${item.id}.${item.extension}`,
        );
        if (needsImageThumbnail(item.mediaType)) {
            return this.processImage(item.id, inputPath);
        }

        const outputPath = join(
            this.configService.get('UPLOAD_DIRECTORY')!,
            'thumbnails',
            `${item.id}.png`,
        );
        await mkdir(dirname(outputPath), { recursive: true });

        try {
            const command = 'ffmpeg';
            const args = [
                '-i',
                inputPath,
                '-update',
                'true',
                '-frames:v',
                '1',
                '-q:v',
                '2',
                '-vf',
                'thumbnail,scale=300:300:force_original_aspect_ratio=increase',
                outputPath,
            ];
            await this.runSpawnCommand(command, args);
            return true;
        } catch (error) {
            throw new InternalServerErrorException(
                error instanceof Error ? error.message : String(error),
            );
        }
    }

    /** Sets the thumbnail path once the file is there, so apps can rely on it. */
    private async processImage(id: string, inputPath: string) {
        const thumbnailPath = imageThumbnailPath(id);
        const outputPath = join(
            this.configService.get('UPLOAD_DIRECTORY')!,
            thumbnailPath,
        );
        await mkdir(dirname(outputPath), { recursive: true });

        let saved = false;
        try {
            await createImageThumbnail(inputPath, outputPath);
            const { affected } = await this.mediaItemRepository.update(id, {
                thumbnailPath,
            });
            // Nothing is updated if the item was deleted in the meantime.
            saved = !!affected;
        } finally {
            if (!saved) await rm(outputPath, { force: true });
        }
        return saved;
    }
}
