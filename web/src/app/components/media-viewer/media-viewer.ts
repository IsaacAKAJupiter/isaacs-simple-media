import { isPlatformBrowser } from '@angular/common';
import {
  Component,
  computed,
  effect,
  ElementRef,
  inject,
  input,
  linkedSignal,
  OnDestroy,
  OnInit,
  output,
  PLATFORM_ID,
  signal,
  viewChild,
} from '@angular/core';
import { RouterLink } from '@angular/router';
import HLS from 'hls.js';
import { MediaItemApi, MediaItemDto } from '../../../../typescript-axios';
import { ConfigService } from '../../services/config';
import { MediaURLService } from '../../services/media-url';
import { PlaybackService } from '../../services/playback';

/** How long a slideshow can show each picture, in seconds. */
export const SLIDESHOW_SECONDS = [3, 5, 10, 30];

const STORAGE_KEY = 'slideshowSeconds';

/** How many items before the last one count as near the end. */
const END_MARGIN = 5;

/** Shows a list of media one at a time, with buttons and arrow keys to move. */
@Component({
  selector: 'app-media-viewer',
  imports: [RouterLink],
  templateUrl: './media-viewer.html',
  styleUrl: './media-viewer.css',
  host: { '(document:keydown)': 'onKeydown($event)' },
})
export class MediaViewer implements OnInit, OnDestroy {
  private readonly configService = inject(ConfigService);
  private readonly platformID = inject(PLATFORM_ID);
  private readonly playbackService = inject(PlaybackService);
  readonly mediaURLService = inject(MediaURLService);

  readonly items = input.required<MediaItemDto[]>();
  readonly startIndex = input(0);
  readonly showCategories = input(false);

  /** Emits the item after moving to another one. */
  readonly moved = output<MediaItemDto>();
  /** Emits when few items are left, so that the page can add more. */
  readonly nearEnd = output<void>();
  readonly close = output<void>();

  readonly index = linkedSignal(() => this.startIndex());
  readonly mediaItem = computed<MediaItemDto | undefined>(() => this.items()[this.index()]);
  readonly isImage = computed(() => !!this.mediaItem()?.mediaType.startsWith('image/'));
  readonly isVideo = computed(() => !!this.mediaItem()?.mediaType.startsWith('video/'));
  readonly mediaURL = computed(() => {
    const mediaItem = this.mediaItem();
    return `${this.configService.getBaseURL()}/static/${mediaItem?.id}.${mediaItem?.extension}`;
  });
  readonly hlsURL = computed(
    () => `${this.configService.getBaseURL()}/static/hls/${this.mediaItem()?.id}/stream.m3u8`,
  );
  readonly categoryLinks = computed(() => {
    const categories = (this.mediaItem()?.categories ?? []).map((c) => ({
      name: c.name,
      thumbnail: c.thumbnail,
      link: ['/category', c.id],
    }));
    return categories.length > 0
      ? categories
      : [{ name: 'Uncategorised', thumbnail: null, link: ['/uncategorised'] }];
  });

  readonly favourite = linkedSignal(() => !!this.mediaItem()?.favourite);

  readonly slideshowSeconds = SLIDESHOW_SECONDS;
  readonly playing = signal(false);
  readonly seconds = signal(this.loadSeconds());
  /**
   * Whether the slideshow can start timing the current item: a picture once it
   * has loaded, and a video only if it cannot be played.
   */
  readonly timed = linkedSignal({
    source: this.mediaItem,
    computation: () => !this.isImage() && !this.isVideo(),
  });

  readonly videoPlayer = viewChild<ElementRef<HTMLVideoElement>>('videoPlayer');

  private stopTracking?: () => void;

  constructor() {
    effect(() => {
      if (this.index() >= this.items().length - END_MARGIN) this.nearEnd.emit();
    });

    effect((onCleanup) => {
      const milliseconds = this.seconds() * 1000;
      if (!this.playing() || !this.timed()) return;

      this.preloadNext();
      const timer = setTimeout(() => this.advance(), milliseconds);
      onCleanup(() => clearTimeout(timer));
    });

    effect((onCleanup) => {
      const video = this.videoPlayer()?.nativeElement;
      const item = this.mediaItem();
      const url = this.hlsURL();
      if (!video || !item) return;

      const stopTracking = this.playbackService.track(item, video);
      this.stopTracking = stopTracking;
      onCleanup(stopTracking);
      if (HLS.isSupported()) {
        const hls = new HLS();
        hls.on(HLS.Events.ERROR, (_, data) => {
          if (data.fatal) this.timed.set(true);
        });
        hls.loadSource(url);
        hls.attachMedia(video);
        onCleanup(() => hls.destroy());
      } else if (video.canPlayType('application/vnd.apple.mpegurl')) {
        video.src = url;
      }
    });
  }

  ngOnInit() {
    if (!isPlatformBrowser(this.platformID)) return;

    document.body.classList.add('overflow-hidden');
  }

  ngOnDestroy() {
    if (!isPlatformBrowser(this.platformID)) return;

    document.body.classList.remove('overflow-hidden');
  }

  /** Closes, after starting to save the position so that the page can wait for it. */
  leave() {
    this.stopTracking?.();
    this.close.emit();
  }

  move(by: number) {
    const item = this.items()[this.index() + by];
    if (!item) return;

    this.index.update((i) => i + by);
    this.moved.emit(item);
  }

  /** Changes the item itself as well, as the page shares it. */
  async toggleFavourite() {
    const item = this.mediaItem();
    if (!item) return;

    const favourite = !this.favourite();
    const show = (value: boolean) => {
      item.favourite = value;
      if (this.mediaItem() === item) this.favourite.set(value);
    };
    show(favourite);
    try {
      const api = new MediaItemApi(undefined, this.configService.getBaseURL());
      if (favourite) await api.addToFavourites(item.id);
      else await api.removeFromFavourites(item.id);
    } catch {
      show(!favourite);
      alert('Failed changing the favourite.');
    }
  }

  togglePlaying() {
    this.playing.update((p) => !p);
  }

  setSeconds(value: string) {
    this.seconds.set(Number(value));
    localStorage.setItem(STORAGE_KEY, value);
  }

  /** Moves the slideshow on, back to the start after the last item. Adds no views. */
  advance() {
    this.index.update((i) => (i + 1) % this.items().length);
  }

  onVideoEnded() {
    if (this.playing()) this.advance();
  }

  onKeydown(event: KeyboardEvent) {
    if (event.key === 'Escape') {
      this.leave();
      return;
    }

    // A focused video uses the arrow keys to seek.
    if (event.target instanceof HTMLVideoElement) return;
    if (event.target instanceof HTMLSelectElement) return;
    if (event.key === ' ' && !(event.target instanceof HTMLButtonElement)) {
      event.preventDefault();
      if (this.items().length > 1) this.togglePlaying();
    }
    if (event.key === 'ArrowLeft') this.move(-1);
    if (event.key === 'ArrowRight') this.move(1);
  }

  private preloadNext() {
    const next = this.items()[(this.index() + 1) % this.items().length];
    if (!next?.mediaType.startsWith('image/')) return;
    new Image().src = `${this.configService.getBaseURL()}/static/${next.id}.${next.extension}`;
  }

  private loadSeconds() {
    const saved = isPlatformBrowser(this.platformID)
      ? Number(localStorage.getItem(STORAGE_KEY))
      : 0;
    return SLIDESHOW_SECONDS.includes(saved) ? saved : 5;
  }
}
