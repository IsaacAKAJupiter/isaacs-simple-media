import {
    Body,
    ConflictException,
    Controller,
    Delete,
    Get,
    HttpCode,
    HttpStatus,
    InternalServerErrorException,
    NotFoundException,
    Param,
    ParseArrayPipe,
    ParseBoolPipe,
    ParseDatePipe,
    ParseEnumPipe,
    ParseIntPipe,
    ParseUUIDPipe,
    Patch,
    Post,
    Put,
    Query,
    UnsupportedMediaTypeException,
    UploadedFile,
    UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import {
    ApiBadRequestResponse,
    ApiBody,
    ApiConflictResponse,
    ApiConsumes,
    ApiCreatedResponse,
    ApiNotFoundResponse,
    ApiOkResponse,
    ApiOperation,
    ApiParam,
    ApiQuery,
    ApiUnsupportedMediaTypeResponse,
} from '@nestjs/swagger';
import { AddOrRemoveSingleCategoryDto } from './dto/add-single-to-category.dto';
import { MediaItemDto } from './dto/media-item.dto';
import { MediaPageDto } from './dto/media-page.dto';
import { PlaybackDto } from './dto/playback.dto';
import { MediaItemService } from './media-item.service';
import { MediaSort } from './media-page';
import { ShuffleMedia, ShuffleOrder } from './shuffle';

const StringListPipe = new ParseArrayPipe({ items: String, optional: true });
const NumberListPipe = new ParseArrayPipe({ items: Number, optional: true });

@Controller('media-item')
export class MediaItemController {
    constructor(private readonly mediaService: MediaItemService) {}

    @Get()
    @ApiOperation({
        operationId: 'findAllMediaItems',
        summary: 'Get all media items.',
    })
    @ApiOkResponse({
        description: 'A list of media items.',
        type: [MediaItemDto],
    })
    findAll() {
        return this.mediaService.findAll();
    }

    @Get('uncategorised')
    @ApiOperation({
        summary: 'Get all media items that are not in any categories.',
    })
    @ApiOkResponse({
        description: 'A list of media items.',
        type: [MediaItemDto],
    })
    uncategorisedMediaItems() {
        return this.mediaService.uncategorisedMediaItems();
    }

    @Get('page')
    @ApiOperation({
        summary: 'Get a page of the media items in a category.',
        description: 'All other filters have to match as well.',
    })
    @ApiQuery({
        name: 'category',
        required: true,
        type: String,
        description:
            'A category ID, uncategorised, favourites, continue-watching or all.',
    })
    @ApiQuery({
        name: 'sort',
        required: false,
        enum: MediaSort,
        description:
            'Defaults to most-viewed. Has no effect on continue-watching.',
    })
    @ApiQuery({
        name: 'cursor',
        required: false,
        type: String,
        description: 'The nextCursor of the page before, with the same sort.',
    })
    @ApiQuery({
        name: 'limit',
        required: false,
        type: Number,
        description: 'The size of the page, up to 500. Defaults to 60.',
    })
    @ApiQuery({
        name: 'search',
        required: false,
        type: String,
        description: 'Words that all have to be in the file name.',
    })
    @ApiQuery({
        name: 'media',
        required: false,
        enum: ShuffleMedia,
        description: 'Only return this kind of media.',
    })
    @ApiQuery({
        name: 'favourites',
        required: false,
        type: Boolean,
        description: 'Whether to only return favourites.',
    })
    @ApiQuery({
        name: 'from',
        required: false,
        type: String,
        description: 'Only return media added at this ISO 8601 time or later.',
    })
    @ApiQuery({
        name: 'to',
        required: false,
        type: String,
        description: 'Only return media added before this ISO 8601 time.',
    })
    @ApiOkResponse({
        description: 'A page of media items.',
        type: MediaPageDto,
    })
    @ApiBadRequestResponse({ description: 'Bad Request.' })
    @ApiNotFoundResponse({ description: 'Category not found.' })
    mediaItemsPage(
        @Query('category') category: string,
        @Query('sort', new ParseEnumPipe(MediaSort, { optional: true }))
        sort?: MediaSort,
        @Query('cursor') cursor?: string,
        @Query('limit', new ParseIntPipe({ optional: true })) limit?: number,
        @Query('search') search?: string,
        @Query('media', new ParseEnumPipe(ShuffleMedia, { optional: true }))
        media?: ShuffleMedia,
        @Query('favourites', new ParseBoolPipe({ optional: true }))
        favourites?: boolean,
        @Query('from', new ParseDatePipe({ optional: true })) from?: Date,
        @Query('to', new ParseDatePipe({ optional: true })) to?: Date,
    ) {
        return this.mediaService.page({
            category,
            sort,
            cursor,
            limit,
            search,
            media,
            favourites,
            from,
            to,
        });
    }

    @Get('favourites')
    @ApiOperation({ summary: 'Get all media items that are favourites.' })
    @ApiOkResponse({
        description: 'A list of media items.',
        type: [MediaItemDto],
    })
    favouriteMediaItems() {
        return this.mediaService.favourites();
    }

    @Get('recycled')
    @ApiOperation({
        summary: 'Get all media items that are in the trash.',
    })
    @ApiOkResponse({
        description: 'A list of media items.',
        type: [MediaItemDto],
    })
    recycledMediaItems() {
        return this.mediaService.recycledMediaItems();
    }

    @Get('shuffle')
    @ApiOperation({ summary: 'Get media items in a random order.' })
    @ApiQuery({
        name: 'order',
        required: false,
        enum: ShuffleOrder,
        description: 'What to favour. Defaults to random.',
    })
    @ApiQuery({
        name: 'media',
        required: false,
        enum: ShuffleMedia,
        description: 'Only return this kind of media.',
    })
    @ApiQuery({
        name: 'includeCategories',
        required: false,
        type: String,
        description: 'Comma-separated category IDs, or uncategorised.',
    })
    @ApiQuery({
        name: 'excludeCategories',
        required: false,
        type: String,
        description: 'Comma-separated category IDs, or uncategorised.',
    })
    @ApiQuery({
        name: 'includeTags',
        required: false,
        type: String,
        description: 'Comma-separated category tag IDs.',
    })
    @ApiQuery({
        name: 'excludeTags',
        required: false,
        type: String,
        description: 'Comma-separated category tag IDs.',
    })
    @ApiQuery({
        name: 'favourites',
        required: false,
        type: Boolean,
        description: 'Whether to only return favourites.',
    })
    @ApiOkResponse({
        description: 'A shuffled list of media items.',
        type: [MediaItemDto],
    })
    @ApiBadRequestResponse({ description: 'Bad Request.' })
    shuffleMediaItems(
        @Query('order', new ParseEnumPipe(ShuffleOrder, { optional: true }))
        order?: ShuffleOrder,
        @Query('media', new ParseEnumPipe(ShuffleMedia, { optional: true }))
        media?: ShuffleMedia,
        @Query('includeCategories', StringListPipe)
        includeCategories?: string[],
        @Query('excludeCategories', StringListPipe)
        excludeCategories?: string[],
        @Query('includeTags', NumberListPipe) includeTags?: number[],
        @Query('excludeTags', NumberListPipe) excludeTags?: number[],
        @Query('favourites', new ParseBoolPipe({ optional: true }))
        favourites?: boolean,
    ) {
        return this.mediaService.shuffle({
            order,
            media,
            includeCategories,
            excludeCategories,
            includeTags,
            excludeTags,
            favourites,
        });
    }

    @Post('upload')
    @HttpCode(HttpStatus.CREATED)
    @UseInterceptors(FileInterceptor('file'))
    @ApiOperation({ summary: 'Upload a single media file' })
    @ApiConsumes('multipart/form-data')
    @ApiBody({
        description: 'The media file to upload and the optional category ID.',
        schema: {
            type: 'object',
            required: ['file'],
            properties: {
                file: {
                    type: 'string',
                    format: 'binary',
                },
                categoryID: {
                    type: 'string',
                    format: 'uuid',
                    description:
                        'Optional UUID of the category to add this media to.',
                    nullable: true,
                },
            },
        },
    })
    @ApiCreatedResponse({
        description: 'File uploaded successfully.',
        type: MediaItemDto,
    })
    @ApiConflictResponse({
        description: 'File is a duplicate of an existing item.',
    })
    @ApiUnsupportedMediaTypeResponse({ description: 'Unsupported file type.' })
    async uploadFile(
        @UploadedFile()
        file: Express.Multer.File,
        @Body('categoryID', new ParseUUIDPipe({ optional: true, version: '4' }))
        categoryID?: string,
    ) {
        const createResult = await this.mediaService.create({
            file,
            categoryID,
            deleteOnFail: true,
        });
        switch (createResult.result) {
            case 'success':
                return createResult.mediaItem;
            case 'duplicate':
                throw new ConflictException();
            case 'error':
                throw new InternalServerErrorException(createResult.message);
            case 'unsupported':
                throw new UnsupportedMediaTypeException();
        }
    }

    @Get(':id')
    @ApiOperation({ summary: 'Retrieve a media item by ID' })
    @ApiParam({
        name: 'id',
        required: true,
        description: 'The ID of the media item to retrieve',
    })
    @ApiOkResponse({
        description: 'The media item has been successfully retrieved.',
        type: MediaItemDto,
    })
    @ApiNotFoundResponse({ description: 'Media item not found.' })
    async getMediaItem(@Param('id') id: string) {
        const item = await this.mediaService.findOne(id);
        if (!item) throw new NotFoundException();
        return item;
    }

    @Delete(':id')
    @ApiOperation({ summary: 'Fully delete a media item.' })
    @ApiParam({
        name: 'id',
        type: 'string',
        format: 'uuid',
        description: 'The UUID of the media item.',
    })
    @ApiOkResponse({
        description: 'Item successfully deleted.',
    })
    @ApiNotFoundResponse({ description: 'Media item not found.' })
    deleteItem(@Param('id', ParseUUIDPipe) id: string) {
        return this.mediaService.remove(id);
    }

    @Post(':id/category')
    @HttpCode(HttpStatus.OK)
    @ApiOperation({ summary: 'Add a media item to a category.' })
    @ApiParam({
        name: 'id',
        type: 'string',
        format: 'uuid',
        description: 'The UUID of the media item.',
    })
    @ApiBody({
        description: 'The body containing the category ID.',
        type: AddOrRemoveSingleCategoryDto,
    })
    @ApiNotFoundResponse({
        description: 'If the media item or category were not found.',
    })
    @ApiBadRequestResponse({
        description: 'If the media item is already in the category.',
    })
    @ApiOkResponse({
        description: 'Item added to category successfully.',
        type: MediaItemDto,
    })
    addMediaItemToCategory(
        @Param('id', ParseUUIDPipe) id: string,
        @Body() body: AddOrRemoveSingleCategoryDto,
    ) {
        return this.mediaService.addToCategory(id, body.categoryID);
    }

    @Delete(':id/category')
    @ApiOperation({ summary: 'Remove a media item from a category.' })
    @ApiParam({
        name: 'id',
        type: 'string',
        format: 'uuid',
        description: 'The UUID of the media item.',
    })
    @ApiBody({
        description: 'The body containing the category ID.',
        type: AddOrRemoveSingleCategoryDto,
    })
    @ApiNotFoundResponse({
        description: 'If the media item or category were not found.',
    })
    @ApiBadRequestResponse({
        description: 'If the media item is not in the category.',
    })
    @ApiOkResponse({
        description: 'Item removed from category successfully.',
        type: MediaItemDto,
    })
    removeMediaItemFromCategory(
        @Param('id', ParseUUIDPipe) id: string,
        @Body() body: AddOrRemoveSingleCategoryDto,
    ) {
        return this.mediaService.removeFromCategory(id, body.categoryID);
    }

    @Patch(':id/views')
    @ApiOperation({ summary: 'Increment the view count of a media item.' })
    @ApiParam({
        name: 'id',
        type: 'string',
        format: 'uuid',
        description: 'The UUID of the media item.',
    })
    @ApiOkResponse({
        description: 'Item views incremented successfully.',
        type: MediaItemDto,
    })
    @ApiNotFoundResponse({ description: 'Media item not found.' })
    incrementViews(@Param('id', ParseUUIDPipe) id: string) {
        return this.mediaService.incrementViews(id);
    }

    @Put(':id/favourite')
    @ApiOperation({ summary: 'Add a media item to the favourites.' })
    @ApiParam({
        name: 'id',
        type: 'string',
        format: 'uuid',
        description: 'The UUID of the media item.',
    })
    @ApiOkResponse({ description: 'Item is a favourite.' })
    @ApiNotFoundResponse({ description: 'Media item not found.' })
    addToFavourites(@Param('id', ParseUUIDPipe) id: string) {
        return this.mediaService.setFavourite(id, true);
    }

    @Delete(':id/favourite')
    @ApiOperation({ summary: 'Remove a media item from the favourites.' })
    @ApiParam({
        name: 'id',
        type: 'string',
        format: 'uuid',
        description: 'The UUID of the media item.',
    })
    @ApiOkResponse({ description: 'Item is not a favourite.' })
    @ApiNotFoundResponse({ description: 'Media item not found.' })
    removeFromFavourites(@Param('id', ParseUUIDPipe) id: string) {
        return this.mediaService.setFavourite(id, false);
    }

    @Put(':id/playback')
    @ApiOperation({
        summary: 'Save how far a video was watched.',
        description:
            'Forgets it instead if the video is short, has barely started or is finished.',
    })
    @ApiParam({
        name: 'id',
        type: 'string',
        format: 'uuid',
        description: 'The UUID of the media item.',
    })
    @ApiBody({ description: 'How far it was watched.', type: PlaybackDto })
    @ApiOkResponse({
        description: 'The changed media item.',
        type: MediaItemDto,
    })
    @ApiNotFoundResponse({ description: 'Media item not found.' })
    savePlayback(
        @Param('id', ParseUUIDPipe) id: string,
        @Body() playback: PlaybackDto,
    ) {
        return this.mediaService.setPlayback(id, playback);
    }

    @Delete(':id/playback')
    @ApiOperation({ summary: 'Forget how far a video was watched.' })
    @ApiParam({
        name: 'id',
        type: 'string',
        format: 'uuid',
        description: 'The UUID of the media item.',
    })
    @ApiOkResponse({
        description: 'The changed media item.',
        type: MediaItemDto,
    })
    @ApiNotFoundResponse({ description: 'Media item not found.' })
    clearPlayback(@Param('id', ParseUUIDPipe) id: string) {
        return this.mediaService.clearPlayback(id);
    }

    @Patch(':id/recycle')
    @ApiOperation({
        summary: 'Move a media item to the recycle bin (soft delete)',
    })
    @ApiParam({
        name: 'id',
        type: 'string',
        format: 'uuid',
        description: 'The UUID of the media item.',
    })
    @ApiOkResponse({
        description: 'Item moved to recycle bin successfully.',
        type: MediaItemDto,
    })
    @ApiNotFoundResponse({ description: 'Media item not found.' })
    recycleMediaItem(@Param('id', ParseUUIDPipe) id: string) {
        return this.mediaService.recycle(id);
    }

    @Patch(':id/un-recycle')
    @ApiOperation({ summary: 'Restore a media item from the recycle bin' })
    @ApiParam({
        name: 'id',
        type: 'string',
        format: 'uuid',
        description: 'The UUID of the media item.',
    })
    @ApiOkResponse({
        description: 'Item restored from recycle bin successfully.',
        type: MediaItemDto,
    })
    @ApiNotFoundResponse({ description: 'Media item not found.' })
    unRecycleMediaItem(@Param('id', ParseUUIDPipe) id: string) {
        return this.mediaService.unRecycle(id);
    }
}
