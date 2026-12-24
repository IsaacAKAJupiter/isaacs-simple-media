import {
    Body,
    Controller,
    DefaultValuePipe,
    Delete,
    Get,
    Param,
    ParseIntPipe,
    ParseUUIDPipe,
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
} from '@nestjs/swagger';
import {
    CreateDismissalDto,
    DismissalDto,
    DuplicateGroupsDto,
} from './dto/duplicates.dto';
import { DuplicatesService } from './duplicates.service';

@Controller('duplicates')
export class DuplicatesController {
    constructor(private readonly duplicatesService: DuplicatesService) {}

    @Get()
    @ApiOperation({
        summary: 'Get groups of images that look the same.',
        description: 'Leaves out trashed images and dismissed groups.',
    })
    @ApiQuery({
        name: 'offset',
        required: false,
        type: Number,
        description: 'How many groups to skip. Defaults to 0.',
    })
    @ApiQuery({
        name: 'limit',
        required: false,
        type: Number,
        description: 'The most groups to return. Defaults to 50.',
    })
    @ApiOkResponse({
        description: 'Groups of similar images, newest first.',
        type: DuplicateGroupsDto,
    })
    @ApiBadRequestResponse({ description: 'Bad Request.' })
    findDuplicates(
        @Query('offset', new DefaultValuePipe(0), ParseIntPipe) offset: number,
        @Query('limit', new DefaultValuePipe(50), ParseIntPipe) limit: number,
    ): Promise<DuplicateGroupsDto> {
        return this.duplicatesService.findGroups(offset, limit);
    }

    @Post('dismissals')
    @ApiOperation({ summary: 'Mark images as not duplicates of each other.' })
    @ApiBody({
        description: 'The body containing the media item IDs.',
        type: CreateDismissalDto,
    })
    @ApiCreatedResponse({
        description: 'The images are no longer grouped together.',
        type: DismissalDto,
    })
    @ApiBadRequestResponse({ description: 'Bad Request.' })
    @ApiNotFoundResponse({ description: 'Media item not found.' })
    dismissDuplicates(@Body() body: CreateDismissalDto): Promise<DismissalDto> {
        return this.duplicatesService.dismiss(body.mediaItemIDs);
    }

    @Delete('dismissals/:id')
    @ApiOperation({ summary: 'Undo marking images as not duplicates.' })
    @ApiParam({
        name: 'id',
        type: 'string',
        format: 'uuid',
        description: 'The UUID of the dismissal.',
    })
    @ApiOkResponse({ description: 'The images can be grouped together again.' })
    @ApiNotFoundResponse({ description: 'Dismissal not found.' })
    undoDismissDuplicates(@Param('id', ParseUUIDPipe) id: string) {
        return this.duplicatesService.undoDismiss(id);
    }
}
