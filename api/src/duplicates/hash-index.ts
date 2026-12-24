/**
 * The most bits that can differ between the hashes of similar images. This only
 * finds candidates, isSimilar has the final say.
 */
export const MAX_HASH_DISTANCE = 18;

/**
 * Keeps the hashes of all images in memory. Going through 50,000 of them takes
 * less than a millisecond.
 */
export class HashIndex {
    private readonly ids: string[] = [];
    private readonly low: number[] = [];
    private readonly high: number[] = [];

    add(id: string, hash: Buffer) {
        this.ids.push(id);
        this.low.push(hash.readInt32LE(0));
        this.high.push(hash.readInt32LE(4));
    }

    /** Returns the IDs of the images with a hash that is close. */
    findClose(hash: Buffer): string[] {
        const low = hash.readInt32LE(0);
        const high = hash.readInt32LE(4);
        return this.ids.filter(
            (_, i) =>
                countBits(low ^ this.low[i]) + countBits(high ^ this.high[i]) <=
                MAX_HASH_DISTANCE,
        );
    }
}

function countBits(value: number): number {
    value -= (value >>> 1) & 0x55555555;
    value = (value & 0x33333333) + ((value >>> 2) & 0x33333333);
    value = (value + (value >>> 4)) & 0x0f0f0f0f;
    return Math.imul(value, 0x01010101) >>> 24;
}
