import { ApiProperty } from '@nestjs/swagger';
import { ArrayMaxSize, ArrayMinSize, IsArray, IsUUID } from 'class-validator';
import { MediaItemDto } from 'src/media-item/dto/media-item.dto';

export class DuplicateImageDto {
    @ApiProperty({ description: 'The image, with its categories.' })
    item!: MediaItemDto;

    @ApiProperty({
        example: 1920,
        description: 'The width of the image in pixels.',
    })
    width!: number;

    @ApiProperty({
        example: 1080,
        description: 'The height of the image in pixels.',
    })
    height!: number;
}

export class DuplicateGroupDto {
    @ApiProperty({
        description: 'The similar images, with the best quality one first.',
        type: [DuplicateImageDto],
    })
    images!: DuplicateImageDto[];
}

export class DuplicateGroupsDto {
    @ApiProperty({
        description: 'The requested groups.',
        type: [DuplicateGroupDto],
    })
    groups!: DuplicateGroupDto[];

    @ApiProperty({
        example: 12,
        description: 'The number of groups there are in total.',
    })
    total!: number;

    @ApiProperty({
        example: 0,
        description: 'The number of images that have not been checked yet.',
    })
    pending!: number;
}

export class CreateDismissalDto {
    @ApiProperty({
        description: 'The IDs of the images that are not duplicates.',
        type: [String],
    })
    @IsArray()
    @ArrayMinSize(2)
    @ArrayMaxSize(10_000)
    @IsUUID(undefined, { each: true })
    mediaItemIDs!: string[];
}

export class DismissalDto {
    @ApiProperty({
        example: 'a1b2c3d4-e5f6-4a5b-8c9d-0e1f2a3b4c5d',
        description: 'The ID to undo the dismissal with.',
    })
    id!: string;
}
