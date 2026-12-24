import { ApiProperty } from '@nestjs/swagger';
import { IsNumber, Min } from 'class-validator';

export class PlaybackDto {
    @IsNumber()
    @Min(0)
    @ApiProperty({
        example: 754.2,
        description: 'How far the video was watched, in seconds.',
    })
    position!: number;

    @IsNumber()
    @Min(0)
    @ApiProperty({
        example: 3600,
        description: 'How long the video is, in seconds.',
    })
    duration!: number;
}
