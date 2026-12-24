import { TestBed } from '@angular/core/testing';
import { convertToParamMap, provideRouter, Router } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';

import {
  CategoriesApi,
  CategoryTagsApi,
  MediaItemApi,
  MediaItemDto,
} from '../../../../typescript-axios';
import { Category } from '../../routes/category/category';
import { ConfigService } from '../../services/config';
import { filtersFromParams, filtersToParams, startOfDay } from '../../services/media-filters';

describe('Search', () => {
  it('reads and writes the address', () => {
    const params = { search: 'a b', media: 'videos', favourites: 'true', from: '2026-01-31' };
    const filters = filtersFromParams(convertToParamMap({ ...params, to: 'x', other: '1' }));
    expect(filters).toEqual({
      search: 'a b',
      media: 'videos',
      category: '',
      favourites: true,
      from: '2026-01-31',
      to: '',
    });
    expect(filtersToParams(filters)).toEqual({ ...params, favourites: true });
    expect(startOfDay('')).toBeUndefined();
    expect(startOfDay('2026-01-31', 1)).toBe(new Date(2026, 1, 1).toISOString());
  });

  it('searches with the filters of the address and the form', async () => {
    const found = [{ id: 'a', mediaType: 'image/png', extension: 'x', fileName: 'a' }];
    const page = spyOn(MediaItemApi.prototype, 'mediaItemsPage').and.callFake((async () => ({
      data: { items: found as MediaItemDto[], total: found.length, nextCursor: null },
    })) as never);
    const categories = [{ id: 'cats', name: 'Cats' }];
    spyOn(CategoriesApi.prototype, 'findAll').and.resolveTo({ data: categories } as never);
    spyOn(CategoryTagsApi.prototype, 'getCategoryTags').and.resolveTo({ data: [] } as never);
    TestBed.configureTestingModule({
      providers: [provideRouter([{ path: 'search', component: Category }])],
    });
    const config = TestBed.inject(ConfigService);
    spyOn(config, 'isProvisioned').and.returnValue(true);
    spyOn(config, 'getBaseURL').and.returnValue('http://test');

    const harness = await RouterTestingHarness.create('/search?search=dog&category=cats');
    const element = harness.routeNativeElement!;
    const settle = async (milliseconds = 0) => {
      await new Promise((resolve) => setTimeout(resolve, milliseconds));
      harness.detectChanges();
    };
    /** The category and filters of the last request. */
    const last = () => {
      const [category, , , , ...filters] = page.calls.mostRecent().args;
      return [category, ...filters];
    };
    await settle(20);
    await settle();
    expect(last()).toEqual(['cats', 'dog', undefined, undefined, undefined, undefined]);
    expect(element.textContent).toContain('1 result');

    const [media, category] = Array.from(element.querySelectorAll('form select'));
    expect((category as HTMLSelectElement).value).toBe('cats');
    (category as HTMLSelectElement).value = '';
    category.dispatchEvent(new Event('change'));
    (media as HTMLSelectElement).value = 'videos';
    media.dispatchEvent(new Event('change'));
    element.querySelector<HTMLElement>('form [type=checkbox]')!.click();
    const until = element.querySelectorAll<HTMLInputElement>('[type=date]')[1];
    until.value = '2026-01-31';
    until.dispatchEvent(new Event('change'));
    await settle(20);
    const end = new Date(2026, 1, 1).toISOString();
    expect(last()).toEqual(['all', 'dog', 'videos', true, undefined, end]);
    expect(TestBed.inject(Router).url).toBe(
      '/search?search=dog&media=videos&favourites=true&to=2026-01-31',
    );

    const requests = page.calls.count();
    const input = element.querySelector<HTMLInputElement>('[type=search]')!;
    for (const text of ['c', 'ca', 'cat']) {
      input.value = text;
      input.dispatchEvent(new Event('input'));
    }
    found.length = 0;
    await settle(350);
    await settle();
    expect(page.calls.count()).toBe(requests + 1);
    expect(last()[1]).toBe('cat');
    expect(element.textContent).toContain('Nothing found.');
  });
});
