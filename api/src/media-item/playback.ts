/** Shorter videos always start at the beginning, in seconds. */
const MIN_DURATION = 120;

/** Watching less than this doesn't count, as when swiping past a video. */
const MIN_POSITION = 15;

/** Whether a video is worth going on with later: started, but not finished. */
export function isUnfinished(position: number, duration: number) {
    if (duration < MIN_DURATION || position < MIN_POSITION) return false;

    // The end is often credits or a black screen.
    return duration - position > Math.min(30, duration * 0.05);
}
