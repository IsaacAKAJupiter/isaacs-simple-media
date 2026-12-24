import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { statfs } from 'node:fs/promises';
import { MediaItem } from 'src/media-item/entities/media-item.entity';
import { DataSource } from 'typeorm';
import {
    CategoryStatsDto,
    LibraryStatsDto,
    MediaTotalDto,
} from './dto/library-stats.dto';
import { GeneratedFilesService } from './generated-files.service';

@Injectable()
export class StatsService {
    constructor(
        private readonly dataSource: DataSource,
        private readonly configService: ConfigService,
        private readonly generatedFiles: GeneratedFilesService,
    ) {}

    async library(): Promise<LibraryStatsDto> {
        const images = await this.total(
            `recycled_at IS NULL AND media_type NOT LIKE 'video/%'`,
        );
        const videos = await this.total(
            `recycled_at IS NULL AND media_type LIKE 'video/%'`,
        );
        const trash = await this.total('recycled_at IS NOT NULL');
        const uncategorised = await this.total(
            'recycled_at IS NULL AND id NOT IN (SELECT media_item_id FROM category_media_items)',
        );
        const categories: CategoryStatsDto[] = await this.dataSource.query(
            `SELECT category.id, category.name, COUNT(item.id) AS count, COALESCE(SUM(item.size), 0) AS size
            FROM categories category
            LEFT JOIN category_media_items link ON link.category_id = category.id
            LEFT JOIN media_items item ON item.id = link.media_item_id AND item.recycled_at IS NULL
            GROUP BY category.id
            ORDER BY size DESC, LOWER(category.name)`,
        );

        const trashed: { id: string }[] = await this.dataSource.query(
            'SELECT id FROM media_items WHERE recycled_at IS NOT NULL',
        );
        const trashedIDs = new Set(trashed.map((item) => item.id));
        let generatedSize = 0;
        for (const [id, size] of await this.generatedFiles.sizes()) {
            if (trashedIDs.has(id)) trash.size += size;
            else generatedSize += size;
        }

        return {
            images,
            videos,
            trash,
            generatedSize,
            totalSize: images.size + videos.size + trash.size + generatedSize,
            diskFree: await this.diskFree(),
            categories,
            uncategorised,
        };
    }

    private async total(where: string): Promise<MediaTotalDto> {
        const total = await this.dataSource
            .getRepository(MediaItem)
            .createQueryBuilder()
            .select('COUNT(*)', 'count')
            .addSelect('COALESCE(SUM(size), 0)', 'size')
            .where(where)
            .getRawOne<MediaTotalDto>();
        return total!;
    }

    private async diskFree(): Promise<number | null> {
        try {
            const { bavail, bsize } = await statfs(
                this.configService.get<string>('UPLOAD_DIRECTORY')!,
            );
            return bavail * bsize;
        } catch {
            return null;
        }
    }
}
