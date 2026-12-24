import { BullModule } from '@nestjs/bullmq';
import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { ScheduleModule } from '@nestjs/schedule';
import { TypeOrmModule } from '@nestjs/typeorm';
import * as joi from 'joi';
import { AppController } from './app.controller';
import { AppService } from './app.service';
import { CategoryModule } from './category/category.module';
import { dataSourceOptions } from './data-source';
import { DuplicatesModule } from './duplicates/duplicates.module';
import { FileWatcherModule } from './file-watcher/file-watcher.module';
import { JobsModule } from './jobs/jobs.module';
import { MediaItemModule } from './media-item/media-item.module';
import { StaticDocsModule } from './static-docs/static-docs.module';
import { StatsModule } from './stats/stats.module';
import { CategoryTagModule } from './category-tag/category-tag.module';

const envSchema = joi.object({
    PORT: joi.number().port().default(3333),
    REDIS_HOST: joi.string().default('localhost'),
    REDIS_PORT: joi.number().port().default(6379),
    REDIS_KEY_PREFIX: joi.string().default('bull_ism'),
    DATABASE_PATH: joi.string().default('ism.db'),
    UPLOAD_DIRECTORY: joi.string().default('./upload'),
    IMPORT_DIRECTORY: joi.string().default('./import'),
    TRASH_RETENTION_DAYS: joi.number().min(0).default(0),
    SHOW_CONTINUE_WATCHING: joi.boolean().default(true),
});

@Module({
    imports: [
        ConfigModule.forRoot({
            validationSchema: envSchema,
            isGlobal: true,
            expandVariables: true,
        }),
        TypeOrmModule.forRootAsync({
            inject: [ConfigService],
            useFactory: async (config: ConfigService) =>
                dataSourceOptions(config.get('DATABASE_PATH')),
        }),
        ScheduleModule.forRoot(),
        BullModule.forRootAsync({
            inject: [ConfigService],
            useFactory: async (config: ConfigService) => ({
                prefix: config.get('REDIS_KEY_PREFIX'),
                connection: {
                    host: config.get('REDIS_HOST'),
                    port: config.get('REDIS_PORT'),
                },
            }),
        }),
        StaticDocsModule,
        CategoryModule,
        MediaItemModule,
        FileWatcherModule,
        JobsModule,
        CategoryTagModule,
        DuplicatesModule,
        StatsModule,
    ],
    controllers: [AppController],
    providers: [AppService],
})
export class AppModule {}
