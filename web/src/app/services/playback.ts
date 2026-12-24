import { inject, Injectable } from '@angular/core';
import { MediaItemApi, MediaItemDto } from '../../../typescript-axios';
import { ConfigService } from './config';

/** How often to save the position while a video plays, in milliseconds. */
const SAVE_INTERVAL = 10_000;

/** The API doesn't remember shorter videos, so they aren't worth a request. */
const MIN_DURATION = 120;

/** Goes on with videos where they were left, on any device. */
@Injectable({ providedIn: 'root' })
export class PlaybackService {
  private readonly configService = inject(ConfigService);

  private saving: Promise<unknown> = Promise.resolve();

  /** Resolves once the last position has been saved. */
  settled() {
    return this.saving;
  }

  /**
   * Moves a video to where it was left, and saves how far it gets. Changes the
   * item itself as well, as the page shares it. Returns a function that saves the
   * position a last time and stops.
   */
  track(item: MediaItemDto, video: HTMLVideoElement): () => void {
    const api = new MediaItemApi(undefined, this.configService.getBaseURL());
    // Asked for here, as the item may have been loaded before it was played. It
    // may even have been closed just now.
    const saved = this.saving
      .then(() => api.getMediaItem(item.id))
      .then(
        ({ data }) => data.playbackPosition ?? 0,
        () => 0,
      );

    let ready = false;
    let stopped = false;
    /** Set when the video starts over, after which it counts as finished. */
    let finished = false;
    let position = 0;
    let duration = 0;
    let savedPosition = 0;
    let savedAt = Date.now();

    const save = () => {
      if (!ready || duration < MIN_DURATION || !Number.isFinite(duration)) return;
      if (Math.abs(position - savedPosition) < 1) return;

      savedPosition = position;
      savedAt = Date.now();
      const body = { position, duration };
      this.saving = this.saving
        .then(() => api.savePlayback(item.id, body))
        .then(({ data }) => {
          item.playbackPosition = data.playbackPosition;
          item.playbackDuration = data.playbackDuration;
        })
        .catch((e) => console.error('Failed saving the position.', e));
    };

    const resume = async () => {
      const start = await saved;
      if (stopped || ready) return;
      // Someone may have picked another position in the meantime.
      if (start > 0 && video.currentTime < 5) {
        video.currentTime = start;
        position = savedPosition = start;
      }
      ready = true;
    };

    const update = () => {
      if (!ready || finished) return;
      duration = video.duration;
      if (video.loop && position > duration - 2 && video.currentTime < 2) {
        finished = true;
        position = duration;
        save();
        return;
      }
      position = video.currentTime;
      if (Date.now() - savedAt >= SAVE_INTERVAL) save();
    };
    const updateAndSave = () => {
      update();
      if (!finished) save();
    };

    video.addEventListener('loadedmetadata', resume);
    video.addEventListener('timeupdate', update);
    video.addEventListener('pause', updateAndSave);
    video.addEventListener('ended', updateAndSave);
    return () => {
      video.removeEventListener('loadedmetadata', resume);
      video.removeEventListener('timeupdate', update);
      video.removeEventListener('pause', updateAndSave);
      video.removeEventListener('ended', updateAndSave);
      // The element may show another video already, so this uses what is known.
      if (!finished) save();
      stopped = true;
    };
  }
}
