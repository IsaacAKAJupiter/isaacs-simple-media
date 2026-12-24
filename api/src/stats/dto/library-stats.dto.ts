import { ApiProperty } from '@nestjs/swagger';

export class MediaTotalDto {
    @ApiProperty({ example: 123, description: 'The number of media items.' })
    count!: number;

    @ApiProperty({
        example: 123456,
        description: 'The size of their files in bytes.',
    })
    size!: number;
}

export class CategoryStatsDto extends MediaTotalDto {
    @ApiProperty({
        example: 'a1b2c3d4-e5f6-4a5b-8c9d-0e1f2a3b4c5d',
        description: 'The ID of the category.',
    })
    id!: string;

    @ApiProperty({
        example: 'Nature',
        description: 'The name of the category.',
    })
    name!: string;
}

export class LibraryStatsDto {
    @ApiProperty({
        description: 'The images that are not in the trash.',
        type: MediaTotalDto,
    })
    images!: MediaTotalDto;

    @ApiProperty({
        description: 'The videos that are not in the trash.',
        type: MediaTotalDto,
    })
    videos!: MediaTotalDto;

    @ApiProperty({
        description:
            'The media in the trash. The size includes everything that was made from it, so it is what emptying the trash frees.',
        type: MediaTotalDto,
    })
    trash!: MediaTotalDto;

    @ApiProperty({
        example: 123456,
        description:
            'The size of the thumbnails and streaming copies of media that is not in the trash, in bytes.',
    })
    generatedSize!: number;

    @ApiProperty({
        example: 123456,
        description: 'Everything above together, in bytes.',
    })
    totalSize!: number;

    @ApiProperty({
        example: 123456,
        description:
            'The space left where media is stored, in bytes. Null if unknown.',
        type: Number,
        nullable: true,
    })
    diskFree!: number | null;

    @ApiProperty({
        description:
            'All categories, largest first. Media in several categories counts for each of them.',
        type: [CategoryStatsDto],
    })
    categories!: CategoryStatsDto[];

    @ApiProperty({
        description: 'The media that is in no category.',
        type: MediaTotalDto,
    })
    uncategorised!: MediaTotalDto;
}
