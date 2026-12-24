import { MigrationInterface, QueryRunner } from 'typeorm';

export class AddMediaItemPlayback1798120000000 implements MigrationInterface {
    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(
            `ALTER TABLE "media_items" ADD "playback_position" real`,
        );
        await queryRunner.query(
            `ALTER TABLE "media_items" ADD "playback_duration" real`,
        );
        await queryRunner.query(
            `ALTER TABLE "media_items" ADD "played_at" datetime`,
        );
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        for (const column of [
            'played_at',
            'playback_duration',
            'playback_position',
        ]) {
            await queryRunner.query(
                `ALTER TABLE "media_items" DROP COLUMN "${column}"`,
            );
        }
    }
}
