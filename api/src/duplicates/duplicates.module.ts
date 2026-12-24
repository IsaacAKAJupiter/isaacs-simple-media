import { Module } from '@nestjs/common';
import { DuplicatesController } from './duplicates.controller';
import { DuplicatesService } from './duplicates.service';
import { FingerprintService } from './fingerprint.service';

@Module({
    controllers: [DuplicatesController],
    providers: [DuplicatesService, FingerprintService],
})
export class DuplicatesModule {}
