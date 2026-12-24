import { Entity, PrimaryColumn } from 'typeorm';

/**
 * An image that the user marked as not a duplicate of the others with the same
 * dismissal ID.
 */
@Entity('duplicate_dismissals')
export class DuplicateDismissal {
    @PrimaryColumn('uuid', { name: 'dismissal_id' })
    dismissalID!: string;

    @PrimaryColumn('uuid', { name: 'media_item_id' })
    mediaItemID!: string;
}
