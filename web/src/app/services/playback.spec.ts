import { TestBed } from '@angular/core/testing';

import { MediaItemApi, MediaItemDto } from '../../../typescript-axios';
import { PlaybackService } from './playback';

/** Has the parts of a video element that matter here. */
class FakeVideo extends EventTarget {
  currentTime = 0;
  duration = 1000;
  loop = true;

  async emit(type: string) {
    this.dispatchEvent(new Event(type));
    for (let i = 0; i < 10; i++) await Promise.resolve();
  }

  async playTo(seconds: number) {
    this.currentTime = seconds;
    await this.emit('timeupdate');
  }
}

describe('PlaybackService', () => {
  let service: PlaybackService;
  let video: FakeVideo;
  let item: MediaItemDto;
  let saves: number[];
  let saved: number | null;

  beforeEach(() => {
    jasmine
      .clock()
      .install()
      .mockDate(new Date(2026, 0, 1));
    service = TestBed.inject(PlaybackService);
    video = new FakeVideo();
    item = { id: 'a' } as MediaItemDto;
    saves = [];
    saved = null;
    spyOn(MediaItemApi.prototype, 'getMediaItem').and.callFake(
      async () => ({ data: { playbackPosition: saved } }) as never,
    );
    spyOn(MediaItemApi.prototype, 'savePlayback').and.callFake((async (
      _: string,
      { position, duration }: { position: number; duration: number },
    ) => {
      saves.push(position);
      const unfinished = position < duration - 30;
      return { data: { playbackPosition: unfinished ? position : null } };
    }) as never);
  });

  afterEach(() => jasmine.clock().uninstall());

  const track = () => service.track(item, video as unknown as HTMLVideoElement);

  it('goes on where the video was left, and saves now and then', async () => {
    saved = 300;
    const stop = track();
    await video.emit('loadedmetadata');
    expect(video.currentTime).toBe(300);

    await video.playTo(305);
    expect(saves).toEqual([]);
    jasmine.clock().tick(10_000);
    await video.playTo(310);
    await video.playTo(311);
    expect(saves).toEqual([310]);
    await video.playTo(320);
    await video.emit('pause');
    expect(saves).toEqual([310, 320]);

    await video.playTo(330);
    // The next video has taken its place.
    video.currentTime = 0;
    stop();
    await service.settled();
    expect(saves).toEqual([310, 320, 330]);
    expect(item.playbackPosition).toBe(330);

    await video.playTo(500);
    await video.emit('pause');
    expect(saves).toHaveSize(3);
  });

  it('saves nothing for a video that was only opened, or is short', async () => {
    saved = 300;
    const stop = track();
    await video.emit('loadedmetadata');
    await video.playTo(300.4);
    stop();

    saved = null;
    video.duration = 60;
    video.currentTime = 0;
    const stopShort = track();
    await video.emit('loadedmetadata');
    await video.playTo(40);
    stopShort();
    await service.settled();
    expect(saves).toEqual([]);
  });

  it('counts a video as finished when it starts over', async () => {
    item.playbackPosition = 900;
    const stop = track();
    await video.emit('loadedmetadata');
    await video.playTo(999.5);
    await video.playTo(0.2);
    expect(saves).toEqual([1000]);
    await video.playTo(200);
    await video.emit('pause');
    stop();
    await service.settled();
    expect(saves).toEqual([1000]);
    expect(item.playbackPosition).toBeNull();
  });

  it('keeps a position that was picked before the saved one arrived', async () => {
    saved = 300;
    track();
    video.currentTime = 700;
    await video.emit('loadedmetadata');
    expect(video.currentTime).toBe(700);
  });
});
