import { BadRequestException, Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { randomUUID } from 'node:crypto';
import { EntityManager, In, Repository } from 'typeorm';
import { CategoryTag } from '../category-tag/entities/category-tag.entity';
import { MediaItem } from '../media-item/entities/media-item.entity';
import { CategoryMediaAction } from './category-media-action';
import { AddCategoryTagDto } from './dto/add-category-tag.dto';
import { CreateCategoryDto } from './dto/create-category.dto';
import { UpdateCategoryDto } from './dto/update-category.dto';
import { Category } from './entities/category.entity';
import { hideRecycled } from './hide-recycled';

@Injectable()
export class CategoryService {
    constructor(
        @InjectRepository(Category)
        private categoryRepository: Repository<Category>,
        @InjectRepository(CategoryTag)
        private categoryTagRepository: Repository<CategoryTag>,
    ) {}

    async create(createCategoryDto: CreateCategoryDto) {
        const id = randomUUID();
        const { tags, ...categoryData } = createCategoryDto;
        const category = this.categoryRepository.create({
            ...categoryData,
            id,
        });
        await this.categoryRepository.save(category);

        if (tags && tags.length > 0) {
            const tagEntities = await this.categoryTagRepository.findBy({
                id: In(tags),
            });
            category.tags = tagEntities;
            await this.categoryRepository.save(category);
        }
        return category;
    }

    async findAll(includeMedia = true) {
        const categories = await this.categoryRepository.find({
            relations: {
                mediaItems: includeMedia && {
                    categories: {
                        thumbnail: true,
                    },
                },
                thumbnail: true,
                tags: true,
            },
        });
        return categories.map(hideRecycled);
    }

    async findOne(id: string, includeMedia = true) {
        const category = await this.categoryRepository.findOne({
            where: { id },
            relations: {
                mediaItems: includeMedia && {
                    categories: {
                        thumbnail: true,
                    },
                },
                thumbnail: true,
                tags: true,
            },
        });
        if (!category) return null;

        hideRecycled(category);
        if (!includeMedia) return category;

        return {
            ...category,
            mediaItems: category.mediaItems.sort((a, b) => b.views - a.views),
        };
    }

    async update(id: string, updateCategoryDto: UpdateCategoryDto) {
        const category = await this.categoryRepository.findOneBy({ id });
        if (!category) return null;

        const newCategory = { ...category, ...updateCategoryDto };
        await this.categoryRepository.save(newCategory);
        return newCategory;
    }

    /**
     * Deletes a category, and moves or trashes its media first if asked to.
     */
    async remove(
        id: string,
        media = CategoryMediaAction.Keep,
        moveTo?: string,
        includeShared = false,
    ) {
        return this.categoryRepository.manager.transaction(async (manager) => {
            const category = await manager.findOneBy(Category, { id });
            if (!category) return null;

            if (media === CategoryMediaAction.Move) {
                if (
                    !moveTo ||
                    moveTo === id ||
                    !(await manager.existsBy(Category, { id: moveTo }))
                ) {
                    throw new BadRequestException(
                        'The category to move the media to does not exist.',
                    );
                }

                // Ignores items that are already in the other category.
                await manager.query(
                    `INSERT OR IGNORE INTO category_media_items (category_id, media_item_id)
                    SELECT ?, media_item_id FROM category_media_items WHERE category_id = ?`,
                    [moveTo, id],
                );
            } else if (media === CategoryMediaAction.Trash) {
                await this.trashMedia(manager, id, includeShared);
            }

            return manager.remove(category);
        });
    }

    /** Trashes the media in a category, and keeps the category. */
    async recycleMedia(id: string, includeShared = false) {
        const { manager } = this.categoryRepository;
        if (!(await manager.existsBy(Category, { id }))) return false;

        await this.trashMedia(manager, id, includeShared);
        return true;
    }

    async addTag(id: string, addCategoryTagDto: AddCategoryTagDto) {
        const category = await this.findOneWithTags(id);
        if (!category) return null;

        const tag = await this.categoryTagRepository.findOneBy({
            id: addCategoryTagDto.tagID,
        });
        if (!tag) return null;

        category.tags.push(tag);
        await this.categoryRepository.save(category);
        return this.findOne(id);
    }

    async removeTag(id: string, tagID: number) {
        const category = await this.findOneWithTags(id);
        if (!category) return null;

        const tag = await this.categoryTagRepository.findOneBy({
            id: tagID,
        });
        if (!tag) return null;

        category.tags = category.tags.filter((tag) => tag.id !== tagID);
        await this.categoryRepository.save(category);
        return this.findOne(id);
    }

    /** Leaves out items that are also in another category unless includeShared. */
    private async trashMedia(
        manager: EntityManager,
        id: string,
        includeShared: boolean,
    ) {
        const query = manager
            .createQueryBuilder()
            .update(MediaItem)
            .set({ recycledAt: new Date() })
            .where('recycled_at IS NULL')
            .andWhere(
                'id IN (SELECT media_item_id FROM category_media_items WHERE category_id = :id)',
                { id },
            );
        if (!includeShared) {
            query.andWhere(
                'id NOT IN (SELECT media_item_id FROM category_media_items WHERE category_id <> :id)',
            );
        }
        await query.execute();
    }

    /**
     * Loads a category to change its tags. Its media items are left out, so that
     * saving it can't change which items it contains.
     */
    private findOneWithTags(id: string) {
        return this.categoryRepository.findOne({
            where: { id },
            relations: { tags: true },
        });
    }
}
