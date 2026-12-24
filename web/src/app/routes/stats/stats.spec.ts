import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';

import { MediaItemApi, MediaItemDto, StatsApi } from '../../../../typescript-axios';
import { ConfigService } from '../../services/config';
import { formatBytes } from '../../services/format-bytes';
import { Stats } from './stats';

const item = (id: string, size: number) =>
  ({ id, size, mediaType: 'image/png', extension: 'x', fileName: id, categories: [] }) as unknown;

const stats = (trashed: number) => ({
  images: { count: 2 - trashed, size: 3000 - trashed * 2000 },
  videos: { count: 0, size: 0 },
  trash: { count: trashed, size: trashed * 2000 },
  uncategorised: { count: 2 - trashed, size: 3000 - trashed * 2000 },
  generatedSize: 5 * 1024 * 1024,
  totalSize: 3000,
  diskFree: null,
  categories: [{ id: 'cats', name: 'Cats', count: 0, size: 0 }],
});

describe('Stats', () => {
  it('writes sizes', () => {
    expect([0, 1023, 1024, 1536, 200 * 1024, 5 * 1024 ** 4].map(formatBytes)).toEqual([
      '0 B',
      '1023 B',
      '1.0 KB',
      '1.5 KB',
      '200 KB',
      '5.0 TB',
    ]);
  });

  it('shows the totals and trashes a large file', async () => {
    let trashed = 0;
    spyOn(StatsApi.prototype, 'libraryStats').and.callFake(
      async () => ({ data: stats(trashed) }) as never,
    );
    const page = spyOn(MediaItemApi.prototype, 'mediaItemsPage').and.resolveTo({
      data: { items: [item('big', 2000), item('small', 1000)] as MediaItemDto[], nextCursor: null },
    } as never);
    const recycle = spyOn(MediaItemApi.prototype, 'recycleMediaItem').and.callFake(async () => {
      trashed = 1;
      return {} as never;
    });
    await TestBed.configureTestingModule({
      imports: [Stats],
      providers: [provideRouter([])],
    }).compileComponents();
    const config = TestBed.inject(ConfigService);
    spyOn(config, 'isProvisioned').and.returnValue(true);
    spyOn(config, 'getBaseURL').and.returnValue('http://test');

    const fixture = TestBed.createComponent(Stats);
    await fixture.whenStable();
    fixture.detectChanges();
    const element: HTMLElement = fixture.nativeElement;
    expect(page.calls.mostRecent().args.slice(0, 2)).toEqual(['all', 'largest']);
    expect(element.textContent).toContain('5.0 MB');
    expect(element.textContent).not.toContain('free on the server');
    expect(element.textContent).not.toContain('Emptying the trash');

    element.querySelector<HTMLElement>('[aria-label="Move big to trash"]')!.click();
    await fixture.whenStable();
    await new Promise((resolve) => setTimeout(resolve));
    fixture.detectChanges();
    expect(recycle).toHaveBeenCalledOnceWith('big');
    expect(element.textContent).not.toContain('big');
    expect(element.textContent).toContain('Emptying the trash would free 2.0 KB');
  });
});
