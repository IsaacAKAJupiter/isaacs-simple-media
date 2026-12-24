import { Column, Entity, PrimaryColumn } from 'typeorm';

/**
 * What an image looks like, to find similar ones. Kept apart from the media item
 * so that listing media doesn't load it. The database deletes it with the item.
 */
@Entity('image_fingerprints')
export class ImageFingerprint {
    @PrimaryColumn('uuid', { name: 'media_item_id' })
    mediaItemID!: string;

    /** The FINGERPRINT_VERSION it was made with. */
    @Column({ type: 'integer' })
    version!: number;

    /** Null if the image couldn't be read. */
    @Column({ type: 'integer', nullable: true })
    width!: number | null;

    @Column({ type: 'integer', nullable: true })
    height!: number | null;

    /** Null if the image can't be compared, such as a plain or animated one. */
    @Column({ type: 'blob', nullable: true })
    hash!: Buffer | null;

    @Column({ type: 'blob', nullable: true })
    signature!: Buffer | null;
}
