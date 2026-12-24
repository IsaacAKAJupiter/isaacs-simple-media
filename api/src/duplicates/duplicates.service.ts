import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectDataSource } from '@nestjs/typeorm';
import { randomUUID } from 'node:crypto';
import { hideRecycled } from 'src/category/hide-recycled';
import { MediaItem } from 'src/media-item/entities/media-item.entity';
import { DataSource, In } from 'typeorm';
import { DuplicateGroupsDto } from './dto/duplicates.dto';
import { DuplicateDismissal } from './entities/duplicate-dismissal.entity';
import { ImageFingerprint } from './entities/image-fingerprint.entity';
import { SimilarImages } from './entities/similar-images.entity';
import { FingerprintService } from './fingerprint.service';
import { groupImages } from './group-images';

const MAX_GROUPS = 200;

interface ImageRow {
    id: string;
    width: number;
    height: number;
    createdAt: string;
}

@Injectable()
export class DuplicatesService {
    constructor(
        @InjectDataSource() private readonly dataSource: DataSource,
        private readonly fingerprintService: FingerprintService,
    ) {}

    /** Finds groups of similar images that aren't in the trash, newest first. */
    async findGroups(offset = 0, limit = 50): Promise<DuplicateGroupsDto> {
        const images = await this.loadImages();
        const dismissals = await this.loadDismissals();
        const pairs = (
            await this.dataSource.getRepository(SimilarImages).find()
        )
            .map((p): [string, string] => [p.imageID, p.similarID])
            .filter(
                ([a, b]) =>
                    !shareDismissal(dismissals.get(a), dismissals.get(b)),
            );
        const imagesByID = new Map(images.map((image) => [image.id, image]));
        const groups = groupImages([...imagesByID.keys()], pairs);

        const sorted = groups
            .map((group) => {
                const members = group.map((id) => imagesByID.get(id)!);
                const dates = members.map((image) => image.createdAt).sort();
                return { members, newest: dates[dates.length - 1] };
            })
            .sort((a, b) => b.newest.localeCompare(a.newest));
        const start = Math.max(0, offset);
        const count = Math.min(MAX_GROUPS, Math.max(0, limit));
        const page = sorted
            .slice(start, start + count)
            .map((group) => group.members);

        const items = await this.loadItems(page.flat().map((i) => i.id));
        return {
            groups: page
                .map((members) => ({
                    images: members.flatMap(({ id, width, height }) => {
                        const item = items.get(id);
                        return item ? [{ item, width, height }] : [];
                    }),
                }))
                .filter((group) => group.images.length > 1),
            total: groups.length,
            pending: await this.fingerprintService.countPending(),
        };
    }

    /** Stops images from being grouped with each other. */
    async dismiss(mediaItemIDs: string[]): Promise<{ id: string }> {
        const ids = [...new Set(mediaItemIDs)];
        const items = await this.loadItems(ids);
        if (items.size !== ids.length) {
            throw new NotFoundException('No item.');
        }

        const dismissalID = randomUUID();
        await this.dataSource
            .getRepository(DuplicateDismissal)
            .insert(ids.map((mediaItemID) => ({ dismissalID, mediaItemID })));
        return { id: dismissalID };
    }

    async undoDismiss(id: string): Promise<void> {
        const { affected } = await this.dataSource
            .getRepository(DuplicateDismissal)
            .delete({ dismissalID: id });
        if (!affected) throw new NotFoundException('No dismissal.');
    }

    /** Loads the images that look like another one, with the best quality first. */
    private loadImages(): Promise<ImageRow[]> {
        return this.dataSource
            .getRepository(ImageFingerprint)
            .createQueryBuilder('fingerprint')
            .innerJoin(MediaItem, 'item', 'item.id = fingerprint.mediaItemID')
            .select('item.id', 'id')
            .addSelect('item.createdAt', 'createdAt')
            .addSelect('fingerprint.width', 'width')
            .addSelect('fingerprint.height', 'height')
            .where('item.recycledAt IS NULL')
            .andWhere(
                'item.id IN (SELECT image_id FROM similar_images UNION SELECT similar_id FROM similar_images)',
            )
            .orderBy('fingerprint.width * fingerprint.height', 'DESC')
            .addOrderBy('item.size', 'DESC')
            .addOrderBy('item.createdAt', 'ASC')
            .addOrderBy('item.id', 'ASC')
            .getRawMany<ImageRow>();
    }

    /** Returns the IDs of the dismissals that each image is in. */
    private async loadDismissals(): Promise<Map<string, Set<string>>> {
        const dismissals = new Map<string, Set<string>>();
        const rows = await this.dataSource
            .getRepository(DuplicateDismissal)
            .find();
        for (const { mediaItemID, dismissalID } of rows) {
            const ids = dismissals.get(mediaItemID) ?? new Set();
            dismissals.set(mediaItemID, ids.add(dismissalID));
        }
        return dismissals;
    }

    private async loadItems(ids: string[]): Promise<Map<string, MediaItem>> {
        const items = await this.dataSource.getRepository(MediaItem).find({
            where: { id: In(ids) },
            relations: { categories: { thumbnail: true } },
        });
        for (const item of items) item.categories.forEach(hideRecycled);
        return new Map(items.map((item) => [item.id, item]));
    }
}

function shareDismissal(a?: Set<string>, b?: Set<string>): boolean {
    if (!a || !b) return false;
    for (const id of a) if (b.has(id)) return true;
    return false;
}
