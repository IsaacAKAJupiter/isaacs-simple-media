import { MigrationInterface, QueryRunner } from 'typeorm';

export class AddDuplicates1798100000000 implements MigrationInterface {
    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`
            CREATE TABLE "image_fingerprints" (
                "media_item_id" varchar PRIMARY KEY NOT NULL,
                "version" integer NOT NULL,
                "width" integer,
                "height" integer,
                "hash" blob,
                "signature" blob,
                FOREIGN KEY ("media_item_id") REFERENCES "media_items" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
            )
        `);

        await queryRunner.query(`
            CREATE TABLE "similar_images" (
                "image_id" varchar NOT NULL,
                "similar_id" varchar NOT NULL,
                PRIMARY KEY ("image_id", "similar_id"),
                FOREIGN KEY ("image_id") REFERENCES "media_items" ("id") ON DELETE CASCADE ON UPDATE NO ACTION,
                FOREIGN KEY ("similar_id") REFERENCES "media_items" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
            )
        `);
        await queryRunner.query(`
            CREATE INDEX "IDX_similar_images_similar_id" ON "similar_images" ("similar_id")
        `);

        await queryRunner.query(`
            CREATE TABLE "duplicate_dismissals" (
                "dismissal_id" varchar NOT NULL,
                "media_item_id" varchar NOT NULL,
                PRIMARY KEY ("dismissal_id", "media_item_id"),
                FOREIGN KEY ("media_item_id") REFERENCES "media_items" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
            )
        `);
        await queryRunner.query(`
            CREATE INDEX "IDX_duplicate_dismissals_media_item_id" ON "duplicate_dismissals" ("media_item_id")
        `);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`DROP TABLE "duplicate_dismissals"`);
        await queryRunner.query(`DROP TABLE "similar_images"`);
        await queryRunner.query(`DROP TABLE "image_fingerprints"`);
    }
}
