import { CHROMA_SIZE, LUMA_SIZE } from './image-fingerprint';

/**
 * How much two images have to look alike, where 1 is identical. Raise it for
 * fewer false matches, lower it to find more heavily edited copies. Copies that
 * were only resized or recompressed usually score over 0.97. Different pages of
 * text, which are the hardest to tell apart, score up to 0.91.
 */
export const MIN_SIMILARITY = 0.95;

/** The most that colours can differ on average, out of 255. */
export const MAX_COLOUR_DIFFERENCE = 8;

/**
 * The most that any one area can differ in brightness, out of 255. Tells apart
 * images that are the same except for one part, such as a caption.
 */
export const MAX_AREA_DIFFERENCE = 24;

/** How much can be cut off each side, as a share of the size of the image. */
const CROPS = [0, 0.02, 0.04, 0.06, 0.08];

/** Below this, trying to line up the images isn't worth the time. */
const MIN_SIMILARITY_TO_ALIGN = 0.5;

const LUMA_LENGTH = LUMA_SIZE * LUMA_SIZE;
const AREA_SIZE = LUMA_SIZE / 8;

/** How much is cut off the left, top, right and bottom. */
type Crop = [number, number, number, number];

export interface Similarity {
    similarity: number;
    colourDifference: number;
    areaDifference: number;
}

export function isSimilar(a: Uint8Array, b: Uint8Array): boolean {
    const result = compareSignatures(a, b);
    return (
        result.similarity >= MIN_SIMILARITY &&
        result.colourDifference <= MAX_COLOUR_DIFFERENCE &&
        result.areaDifference <= MAX_AREA_DIFFERENCE
    );
}

/** Compares two signatures, allowing for one being a slightly cropped copy. */
export function compareSignatures(a: Uint8Array, b: Uint8Array): Similarity {
    const uncropped: Crop = [0, 0, 0, 0];
    let similarity = correlation(a, b);
    let aligned = { whole: a, part: b, crop: uncropped };

    if (
        similarity >= MIN_SIMILARITY_TO_ALIGN &&
        (similarity < MIN_SIMILARITY ||
            areaDifference(a, b) > MAX_AREA_DIFFERENCE)
    ) {
        for (const [whole, part] of [
            [a, b],
            [b, a],
        ]) {
            const best = findCrop(whole, part);
            if (best.similarity <= similarity) continue;
            similarity = best.similarity;
            aligned = { whole, part, crop: best.crop };
        }
    }

    return {
        similarity,
        colourDifference: colourDifference(a, b),
        areaDifference: areaDifference(
            cropLuma(aligned.whole, aligned.crop),
            aligned.part,
        ),
    };
}

/** Finds the crop of the whole image that looks the most like the part. */
function findCrop(whole: Uint8Array, part: Uint8Array) {
    const crop: Crop = [0, 0, 0, 0];
    let similarity = correlation(whole, part);
    let improved = true;
    while (improved) {
        improved = false;
        for (let side = 0; side < crop.length; side++) {
            for (const amount of CROPS) {
                const previous = crop[side];
                if (amount === previous) continue;
                crop[side] = amount;
                const result = correlation(cropLuma(whole, crop), part);
                if (result > similarity) {
                    similarity = result;
                    improved = true;
                } else {
                    crop[side] = previous;
                }
            }
        }
    }
    return { crop, similarity };
}

/** Cuts off the sides and stretches what is left back to the full size. */
function cropLuma(signature: Uint8Array, crop: Crop): ArrayLike<number> {
    if (crop.every((amount) => amount === 0)) return signature;

    const [left, top, right, bottom] = crop;
    const columns = samplePositions(left, right);
    const rows = samplePositions(top, bottom);
    const result = new Float32Array(LUMA_LENGTH);
    let i = 0;
    for (const row of rows) {
        const above = row.index * LUMA_SIZE;
        const below = above + LUMA_SIZE;
        for (const { index, weight } of columns) {
            const upper =
                signature[above + index] * (1 - weight) +
                signature[above + index + 1] * weight;
            const lower =
                signature[below + index] * (1 - weight) +
                signature[below + index + 1] * weight;
            result[i++] = upper * (1 - row.weight) + lower * row.weight;
        }
    }
    return result;
}

function samplePositions(start: number, end: number) {
    return Array.from({ length: LUMA_SIZE }, (_, i) => {
        const centre = start + ((1 - start - end) * (i + 0.5)) / LUMA_SIZE;
        const position = Math.min(
            LUMA_SIZE - 1,
            Math.max(0, centre * LUMA_SIZE - 0.5),
        );
        const index = Math.min(LUMA_SIZE - 2, Math.floor(position));
        return { index, weight: position - index };
    });
}

/** The correlation in brightness, which ignores overall brightness and contrast. */
function correlation(a: ArrayLike<number>, b: ArrayLike<number>): number {
    let sumA = 0;
    let sumB = 0;
    let sumAA = 0;
    let sumBB = 0;
    let sumAB = 0;
    for (let i = 0; i < LUMA_LENGTH; i++) {
        sumA += a[i];
        sumB += b[i];
        sumAA += a[i] * a[i];
        sumBB += b[i] * b[i];
        sumAB += a[i] * b[i];
    }
    const varianceA = sumAA - (sumA * sumA) / LUMA_LENGTH;
    const varianceB = sumBB - (sumB * sumB) / LUMA_LENGTH;
    if (varianceA <= 0 || varianceB <= 0) return 0;
    return (
        (sumAB - (sumA * sumB) / LUMA_LENGTH) / Math.sqrt(varianceA * varianceB)
    );
}

/**
 * The difference in brightness of the area that differs the most, after taking
 * away the overall difference in brightness.
 */
function areaDifference(a: ArrayLike<number>, b: ArrayLike<number>): number {
    let sum = 0;
    for (let i = 0; i < LUMA_LENGTH; i++) sum += a[i] - b[i];
    const offset = sum / LUMA_LENGTH;

    const areas = new Float64Array(64);
    for (let i = 0; i < LUMA_LENGTH; i++) {
        const row = Math.floor(i / LUMA_SIZE / AREA_SIZE);
        const column = Math.floor((i % LUMA_SIZE) / AREA_SIZE);
        areas[row * 8 + column] += Math.abs(a[i] - b[i] - offset);
    }
    return Math.max(...areas) / (AREA_SIZE * AREA_SIZE);
}

function colourDifference(a: Uint8Array, b: Uint8Array): number {
    const length = CHROMA_SIZE * CHROMA_SIZE * 2;
    let sum = 0;
    for (let i = LUMA_LENGTH; i < LUMA_LENGTH + length; i++) {
        sum += Math.abs(a[i] - b[i]);
    }
    return sum / length;
}
