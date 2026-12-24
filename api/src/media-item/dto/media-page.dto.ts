import { ApiProperty } from '@nestjs/swagger';
import { MediaItemDto } from './media-item.dto';

export class MediaPageDto {
    @ApiProperty({
        description: 'The media items on this page.',
        type: [MediaItemDto],
    })
    items!: MediaItemDto[];

    @ApiProperty({
        example: 123,
        description: 'The number of media items on all pages together.',
    })
    total!: number;

    @ApiProperty({
        description: 'Pass this to get the next page. Null on the last page.',
        type: String,
        nullable: true,
    })
    nextCursor!: string | null;
}
