import {
    BadRequestException,
    Body,
    Controller,
    Delete,
    Get,
    HttpCode,
    HttpStatus,
    InternalServerErrorException,
    NotFoundException,
    Param,
    ParseBoolPipe,
    ParseEnumPipe,
    ParseIntPipe,
    Patch,
    Post,
    Query,
} from '@nestjs/common';
import {
    ApiBadRequestResponse,
    ApiBody,
    ApiCreatedResponse,
    ApiNotFoundResponse,
    ApiOkResponse,
    ApiOperation,
    ApiParam,
    ApiQuery,
    ApiTags,
} from '@nestjs/swagger';
import { CategoryMediaAction } from './category-media-action';
import { CategoryService } from './category.service';
import { AddCategoryTagDto } from './dto/add-category-tag.dto';
import { CategoryDto } from './dto/category.dto';
import { CreateCategoryDto } from './dto/create-category.dto';
import { PatchCategoryDto } from './dto/patch-category.dto';
import { UpdateCategoryDto } from './dto/update-category.dto';

@ApiTags('Categories')
@Controller('category')
export class CategoryController {
    constructor(private readonly categoryService: CategoryService) {}

    @Post()
    @HttpCode(HttpStatus.CREATED)
    @ApiOperation({ summary: 'Create a new category' })
    @ApiBody({
        description: 'The media file to upload.',
        type: CreateCategoryDto,
    })
    @ApiCreatedResponse({
        description: 'The category has been successfully created.',
        type: CategoryDto,
    })
    @ApiBadRequestResponse({ description: 'Bad Request.' })
    async create(@Body() createCategoryDto: CreateCategoryDto) {
        try {
            const category =
                await this.categoryService.create(createCategoryDto);
            return category;
        } catch (e) {
            const message = e instanceof Error ? e.message : `${e}`;
            throw new InternalServerErrorException(message);
        }
    }

    @Get()
    @ApiOperation({ summary: 'Retrieve all categories' })
    @ApiQuery({
        name: 'includeMedia',
        required: false,
        type: Boolean,
        description: 'Whether to return the media items. Defaults to true.',
    })
    @ApiOkResponse({ description: 'List of categories.', type: [CategoryDto] })
    findAll(
        @Query('includeMedia', new ParseBoolPipe({ optional: true }))
        includeMedia?: boolean,
    ) {
        return this.categoryService.findAll(includeMedia);
    }

    @Get(':id')
    @ApiOperation({ summary: 'Retrieve a category by ID' })
    @ApiParam({
        name: 'id',
        required: true,
        description: 'The ID of the category to retrieve',
    })
    @ApiQuery({
        name: 'includeMedia',
        required: false,
        type: Boolean,
        description: 'Whether to return the media items. Defaults to true.',
    })
    @ApiOkResponse({
        description: 'The category has been successfully retrieved.',
        type: CategoryDto,
    })
    @ApiNotFoundResponse({ description: 'Category not found.' })
    async findOne(
        @Param('id') id: string,
        @Query('includeMedia', new ParseBoolPipe({ optional: true }))
        includeMedia?: boolean,
    ) {
        const category = await this.categoryService.findOne(id, includeMedia);
        if (!category) throw new NotFoundException();
        return category;
    }

    @Patch(':id')
    @ApiOperation({ summary: 'Update a category by ID' })
    @ApiParam({
        name: 'id',
        required: true,
        description: 'The ID of the category to update',
    })
    @ApiBody({
        description: 'Partial category body.',
        type: PatchCategoryDto,
    })
    @ApiOkResponse({
        description: 'The category has been successfully updated.',
        type: CategoryDto,
    })
    @ApiNotFoundResponse({ description: 'Category not found.' })
    @ApiBadRequestResponse({ description: 'Bad Request.' })
    async update(
        @Param('id') id: string,
        @Body() updateCategoryDto: UpdateCategoryDto,
    ) {
        try {
            const updatedCategory = await this.categoryService.update(
                id,
                updateCategoryDto,
            );
            return updatedCategory;
        } catch (error) {
            const message = error instanceof Error ? error.message : `${error}`;
            if (message === 'Category not found.') {
                throw new NotFoundException();
            }

            throw new BadRequestException(message);
        }
    }

    @Delete(':id')
    @ApiOperation({ summary: 'Delete a category by ID' })
    @ApiParam({
        name: 'id',
        required: true,
        description: 'The ID of the category to delete',
    })
    @ApiQuery({
        name: 'media',
        required: false,
        enum: CategoryMediaAction,
        description:
            'What to do with the media in the category. Defaults to keep.',
    })
    @ApiQuery({
        name: 'moveTo',
        required: false,
        type: String,
        description:
            'The ID of the category to move the media to, when media is move',
    })
    @ApiQuery({
        name: 'includeShared',
        required: false,
        type: Boolean,
        description:
            'Whether to also trash media that is in another category. Defaults to false.',
    })
    @ApiOkResponse({
        description: 'The category has been successfully deleted.',
    })
    @ApiNotFoundResponse({ description: 'Category not found.' })
    @ApiBadRequestResponse({ description: 'Bad Request.' })
    async remove(
        @Param('id') id: string,
        @Query(
            'media',
            new ParseEnumPipe(CategoryMediaAction, { optional: true }),
        )
        media?: CategoryMediaAction,
        @Query('moveTo') moveTo?: string,
        @Query('includeShared', new ParseBoolPipe({ optional: true }))
        includeShared?: boolean,
    ) {
        const result = await this.categoryService.remove(
            id,
            media,
            moveTo,
            includeShared,
        );
        if (!result) throw new NotFoundException();

        return { message: 'Category deleted successfully.' };
    }

    @Patch(':id/recycle-media')
    @ApiOperation({ summary: 'Recycle the media in a category' })
    @ApiParam({
        name: 'id',
        required: true,
        description: 'The ID of the category to recycle the media of',
    })
    @ApiQuery({
        name: 'includeShared',
        required: false,
        type: Boolean,
        description:
            'Whether to also trash media that is in another category. Defaults to false.',
    })
    @ApiOkResponse({
        description: 'The media has been successfully recycled.',
    })
    @ApiNotFoundResponse({ description: 'Category not found.' })
    @ApiBadRequestResponse({ description: 'Bad Request.' })
    async recycleCategoryMedia(
        @Param('id') id: string,
        @Query('includeShared', new ParseBoolPipe({ optional: true }))
        includeShared?: boolean,
    ) {
        const found = await this.categoryService.recycleMedia(
            id,
            includeShared,
        );
        if (!found) throw new NotFoundException();

        return { message: 'Media recycled successfully.' };
    }

    @Post(':id/tag')
    @ApiOperation({ summary: 'Add a tag to a category' })
    @ApiParam({
        name: 'id',
        required: true,
        description: 'The ID of the category to add a tag to',
    })
    @ApiBody({
        description: 'Tag ID to add.',
        type: AddCategoryTagDto,
    })
    @ApiOkResponse({
        description: 'The tag has been successfully added.',
        type: CategoryDto,
    })
    @ApiNotFoundResponse({ description: 'Category not found.' })
    async addTag(
        @Param('id') id: string,
        @Body() addCategoryTagDto: AddCategoryTagDto,
    ) {
        const result = await this.categoryService.addTag(id, addCategoryTagDto);
        if (!result) throw new NotFoundException();

        return result;
    }

    @Delete(':id/tag/:tagID')
    @ApiOperation({ summary: 'Remove a tag from a category' })
    @ApiParam({
        name: 'id',
        required: true,
        description: 'The ID of the category to remove a tag from',
    })
    @ApiParam({
        name: 'tagID',
        required: true,
        description: 'The ID of the tag to remove',
    })
    @ApiOkResponse({
        description: 'The tag has been successfully removed.',
        type: CategoryDto,
    })
    @ApiNotFoundResponse({ description: 'Category not found.' })
    async removeTag(
        @Param('id') id: string,
        @Param('tagID', ParseIntPipe) tagID: number,
    ) {
        const result = await this.categoryService.removeTag(id, tagID);
        if (!result) throw new NotFoundException();

        return result;
    }
}
