import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { randomUUID } from 'node:crypto';
import { In, Repository } from 'typeorm';
import { CategoryTag } from '../category-tag/entities/category-tag.entity';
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

    async findAll() {
        const categories = await this.categoryRepository.find({
            relations: {
                mediaItems: {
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

    async findOne(id: string) {
        const category = await this.categoryRepository.findOne({
            where: { id },
            relations: {
                mediaItems: {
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

    async remove(id: string) {
        const category = await this.categoryRepository.findOneBy({ id });
        if (!category) return null;

        return await this.categoryRepository.remove(category);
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
