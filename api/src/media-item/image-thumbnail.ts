/** The shortest side of an image thumbnail, in pixels. */
const SIZE = 640;

/**
 * Where the thumbnail of an image is, relative to the upload directory. Those of
 * videos and GIFs are PNG files instead.
 */
export function imageThumbnailPath(id: string) {
    return `thumbnails/${id}.webp`;
}

/** GIFs become videos, so they get a video thumbnail. */
export function needsImageThumbnail(mediaType: string) {
    return mediaType.startsWith('image/') && mediaType !== 'image/gif';
}

/**
 * Writes a smaller, upright version of an image. Only the first frame of an
 * animated image is used.
 */
export async function createImageThumbnail(input: string, output: string) {
    // Loaded here so that a computer that can't run sharp can still run the API.
    const { default: sharp } = await import('sharp');
    // Cached files stay open, which stops Windows from deleting them.
    sharp.cache(false);

    await sharp(input, { failOn: 'none' })
        .rotate()
        .resize({
            width: SIZE,
            height: SIZE,
            fit: 'outside',
            withoutEnlargement: true,
        })
        .webp({ quality: 80 })
        .toFile(output);
}
