/**
 * Loaded only when it is needed, so that a computer that can't run sharp can
 * still run the API.
 */
export async function loadSharp() {
    const { default: sharp } = await import('sharp');
    // Cached files stay open, which stops Windows from deleting them.
    sharp.cache(false);
    return sharp;
}
