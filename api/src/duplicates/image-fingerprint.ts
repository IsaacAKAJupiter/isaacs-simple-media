import { ImageFingerprint } from './entities/image-fingerprint.entity';

/** Raise this when fingerprints change, so that every image gets a new one. */
export const FINGERPRINT_VERSION = 1;

/**
 * Images with less detail than this are never compared, as plain images and
 * smooth gradients would all match each other. It is the standard deviation of
 * the brightness, out of 255, leaving out changes across the whole image. Most
 * photos have over 10.
 */
const MIN_DETAIL = 6;

/**
 * Images are first made this size. Going straight to a tiny size takes
 * shortcuts that turn out differently for copies in another size or format.
 */
const WORKING_SIZE = 256;

/** Brightness is stored as a square of this many pixels, colour as a smaller one. */
export const LUMA_SIZE = 32;
export const CHROMA_SIZE = 8;
const CHROMA_BLOCK = LUMA_SIZE / CHROMA_SIZE;
const LUMA_LENGTH = LUMA_SIZE * LUMA_SIZE;
const CHROMA_LENGTH = CHROMA_SIZE * CHROMA_SIZE;

const HASH_SIZE = 8;
const COSINES = Array.from({ length: HASH_SIZE }, (_, frequency) =>
    Array.from({ length: LUMA_SIZE }, (_, x) =>
        Math.cos(((2 * x + 1) * frequency * Math.PI) / (2 * LUMA_SIZE)),
    ),
);

export type FingerprintValues = Pick<
    ImageFingerprint,
    'width' | 'height' | 'hash' | 'signature'
>;

export const UNREADABLE_IMAGE: FingerprintValues = {
    width: null,
    height: null,
    hash: null,
    signature: null,
};

/**
 * Loaded only when it is needed, so that a computer that can't run sharp can
 * still run the API.
 */
export async function loadSharp() {
    return (await import('sharp')).default;
}

/**
 * Works out what an image looks like. The hash is 64 bits that are mostly the
 * same for similar images, to find candidates quickly. The signature is a tiny
 * copy of the image, to compare those candidates properly.
 */
export async function fingerprintImage(
    file: Buffer,
): Promise<FingerprintValues> {
    const sharp = await loadSharp();
    const image = sharp(file, { failOn: 'none' });
    const metadata = await image.metadata();
    const { width, height } = metadata.autoOrient;

    // Animations can start with the same frame and still be different.
    const isAnimated =
        ['gif', 'webp'].includes(metadata.format) && (metadata.pages ?? 1) > 1;
    if (isAnimated) return { width, height, hash: null, signature: null };

    const working = await image
        .autoOrient()
        .flatten({ background: '#ffffff' })
        .resize(WORKING_SIZE, WORKING_SIZE, {
            fit: 'fill',
            fastShrinkOnLoad: false,
        })
        .toColourspace('srgb')
        .raw()
        .toBuffer({ resolveWithObject: true });
    const { data, info } = await sharp(working.data, { raw: working.info })
        .resize(LUMA_SIZE, LUMA_SIZE)
        .raw()
        .toBuffer({ resolveWithObject: true });

    const luma = new Float64Array(LUMA_LENGTH);
    const chroma = new Float64Array(CHROMA_LENGTH * 2);
    for (let i = 0; i < LUMA_LENGTH; i++) {
        const pixel = i * info.channels;
        const red = data[pixel];
        const green = info.channels >= 3 ? data[pixel + 1] : red;
        const blue = info.channels >= 3 ? data[pixel + 2] : red;
        luma[i] = 0.299 * red + 0.587 * green + 0.114 * blue;

        const row = Math.floor(i / LUMA_SIZE / CHROMA_BLOCK);
        const column = Math.floor((i % LUMA_SIZE) / CHROMA_BLOCK);
        const block = (row * CHROMA_SIZE + column) * 2;
        const share = CHROMA_BLOCK * CHROMA_BLOCK;
        chroma[block] += (0.564 * (blue - luma[i])) / share;
        chroma[block + 1] += (0.713 * (red - luma[i])) / share;
    }

    const frequencies = lowFrequencies(luma);
    if (detail(luma, frequencies) < MIN_DETAIL) {
        return { width, height, hash: null, signature: null };
    }
    return {
        width,
        height,
        hash: perceptualHash(frequencies),
        signature: Buffer.from([
            ...luma.map(Math.round),
            ...chroma.map((value) => Math.round(value + 128)),
        ]),
    };
}

/** How strong each of the lowest frequencies in the image is, from a DCT. */
function lowFrequencies(luma: Float64Array): number[] {
    const frequencies: number[] = [];
    for (const vertical of COSINES) {
        for (const horizontal of COSINES) {
            let sum = 0;
            for (let i = 0; i < LUMA_LENGTH; i++) {
                sum +=
                    luma[i] *
                    horizontal[i % LUMA_SIZE] *
                    vertical[Math.floor(i / LUMA_SIZE)];
            }
            frequencies.push(sum);
        }
    }
    return frequencies;
}

/** The standard deviation of the brightness without broad gradients. */
function detail(luma: Float64Array, frequencies: number[]): number {
    let energy = luma.reduce((sum, value) => sum + value ** 2, 0);
    for (let i = 0; i < frequencies.length; i++) {
        const vertical = Math.floor(i / HASH_SIZE);
        const horizontal = i % HASH_SIZE;
        if (vertical + horizontal > 2) continue;
        const scale = (vertical ? 2 : 1) * (horizontal ? 2 : 1);
        energy -= (frequencies[i] ** 2 * scale) / LUMA_LENGTH;
    }
    return Math.sqrt(Math.max(0, energy) / LUMA_LENGTH);
}

/**
 * A pHash: whether each frequency is stronger than the median. Those hardly
 * change when resizing or recompressing.
 */
function perceptualHash(frequencies: number[]): Buffer {
    // The first is the average brightness, which says nothing about the image.
    const sorted = frequencies.slice(1).sort((a, b) => a - b);
    const median = sorted[Math.floor(sorted.length / 2)];
    const hash = Buffer.alloc(8);
    for (let i = 1; i < frequencies.length; i++) {
        if (frequencies[i] > median) hash[i >> 3] |= 1 << (i & 7);
    }
    return hash;
}
