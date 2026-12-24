import { MigrationInterface, QueryRunner } from 'typeorm';

export class AddMediaItemFavourite1798110000000 implements MigrationInterface {
    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(
            `ALTER TABLE "media_items" ADD "favourite" boolean NOT NULL DEFAULT (0)`,
        );
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(
            `ALTER TABLE "media_items" DROP COLUMN "favourite"`,
        );
    }
}
