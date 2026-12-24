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
  viewChild,
} from '@angular/core';
import HLS from 'hls.js';
import { MediaItemDto } from '../../../../typescript-axios';
import { ConfigService } from '../../services/config';

/** Shows a list of media one at a time, with buttons and arrow keys to move. */
@Component({
  selector: 'app-media-viewer',
  imports: [],
  templateUrl: './media-viewer.html',
  styleUrl: './media-viewer.css',
  host: { '(document:keydown)': 'onKeydown($event)' },
})
export class MediaViewer implements OnInit, OnDestroy {
  private readonly configService = inject(ConfigService);
  private readonly platformID = inject(PLATFORM_ID);

  readonly items = input.required<MediaItemDto[]>();
  readonly startIndex = input(0);
  readonly showCategories = input(false);

  /** Emits the item after moving to another one. */
  readonly moved = output<MediaItemDto>();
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
  readonly categoryNames = computed(
    () => (this.mediaItem()?.categories ?? []).map((c) => c.name).join(', ') || 'Uncategorised',
  );

  readonly videoPlayer = viewChild<ElementRef<HTMLVideoElement>>('videoPlayer');

  constructor() {
    effect((onCleanup) => {
      const video = this.videoPlayer()?.nativeElement;
      const url = this.hlsURL();
      if (!video) return;

      if (HLS.isSupported()) {
        const hls = new HLS();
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

  move(by: number) {
    const item = this.items()[this.index() + by];
    if (!item) return;

    this.index.update((i) => i + by);
    this.moved.emit(item);
  }

  onKeydown(event: KeyboardEvent) {
    if (event.key === 'Escape') {
      this.close.emit();
      return;
    }

    // A focused video uses the arrow keys to seek.
    if (event.target instanceof HTMLVideoElement) return;
    if (event.key === 'ArrowLeft') this.move(-1);
    if (event.key === 'ArrowRight') this.move(1);
  }
}
