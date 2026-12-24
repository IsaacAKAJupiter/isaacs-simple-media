import { Entity, PrimaryColumn } from 'typeorm';

/** Two images that look the same. Found once, when fingerprinting the first. */
@Entity('similar_images')
export class SimilarImages {
    @PrimaryColumn('uuid', { name: 'image_id' })
    imageID!: string;

    @PrimaryColumn('uuid', { name: 'similar_id' })
    similarID!: string;
}
