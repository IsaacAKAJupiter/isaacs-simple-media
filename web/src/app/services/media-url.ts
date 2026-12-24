import { inject, Injectable } from '@angular/core';
import { MediaItemDto } from '../../../typescript-axios';
import { ConfigService } from './config';

@Injectable({ providedIn: 'root' })
export class MediaURLService {
  private readonly configService = inject(ConfigService);

  original(item: MediaItemDto) {
    return `${this.configService.getBaseURL()}/static/${item.id}.${item.extension}`;
  }

  /** A still, small version of an item, or the original of an image without one. */
  thumbnail(item: MediaItemDto) {
    const baseURL = this.configService.getBaseURL();
    if (item.mediaType.startsWith('video/') || item.mediaType === 'image/gif') {
      return `${baseURL}/static/thumbnails/${item.id}.png`;
    }
    return item.thumbnailPath ? `${baseURL}/static/${item.thumbnailPath}` : this.original(item);
  }

  /** Handles the error event of an image whose thumbnail can't be loaded. */
  useOriginal(event: Event, item: MediaItemDto) {
    const img = event.target as HTMLImageElement;
    // The original can fail too, which must not start this again.
    if (item.mediaType.startsWith('video/') || img.dataset['original']) return;

    img.dataset['original'] = 'true';
    img.src = this.original(item);
  }
}
