import { Controller, Get } from '@nestjs/common';
import { ApiOkResponse, ApiOperation } from '@nestjs/swagger';
import { LibraryStatsDto } from './dto/library-stats.dto';
import { StatsService } from './stats.service';

@Controller('stats')
export class StatsController {
    constructor(private readonly statsService: StatsService) {}

    @Get()
    @ApiOperation({ summary: 'Get how much media there is and its size.' })
    @ApiOkResponse({
        description: 'The size of the library.',
        type: LibraryStatsDto,
    })
    libraryStats(): Promise<LibraryStatsDto> {
        return this.statsService.library();
    }
}
