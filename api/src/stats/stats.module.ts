import { Module } from '@nestjs/common';
import { GeneratedFilesService } from './generated-files.service';
import { StatsController } from './stats.controller';
import { StatsService } from './stats.service';

@Module({
    controllers: [StatsController],
    providers: [StatsService, GeneratedFilesService],
})
export class StatsModule {}
