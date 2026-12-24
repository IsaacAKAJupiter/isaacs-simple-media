import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter, Router } from '@angular/router';

import { MediaItemApi, MediaItemDto } from '../../../../typescript-axios';
import { MediaViewer } from './media-viewer';

const item = (id: string, mediaType: string) =>
  ({ id, mediaType, extension: 'x', fileName: id, categories: [] }) as unknown as MediaItemDto;

describe('MediaViewer', () => {
  let component: MediaViewer;
  let fixture: ComponentFixture<MediaViewer>;
  let moved: string[];

  function create(items: MediaItemDto[]) {
    fixture = TestBed.createComponent(MediaViewer);
    component = fixture.componentInstance;
    fixture.componentRef.setInput('items', items);
    moved = [];
    component.moved.subscribe((i) => moved.push(i.id));
    fixture.detectChanges();
  }

  /** Marks the current item as loaded, then waits. */
  function show(milliseconds: number) {
    component.timed.set(true);
    fixture.detectChanges();
    jasmine.clock().tick(milliseconds);
    fixture.detectChanges();
  }

  const playButton = () =>
    fixture.nativeElement.querySelector('[aria-label="Play slideshow"]') as HTMLButtonElement;

  beforeEach(async () => {
    localStorage.removeItem('slideshowSeconds');
    await TestBed.configureTestingModule({
      imports: [MediaViewer],
      providers: [provideRouter([])],
    }).compileComponents();
    jasmine.clock().install();
  });

  afterEach(() => {
    fixture.destroy();
    jasmine.clock().uninstall();
    localStorage.removeItem('slideshowSeconds');
  });

  it('closes and opens a category when its name is clicked', () => {
    const categories = [
      { id: 'cats', name: 'Cats', thumbnail: null },
      { id: 'dogs', name: 'Dogs', thumbnail: item('t', 'image/png') },
    ] as unknown as MediaItemDto['categories'];
    create([{ ...item('a', 'image/png'), categories }, item('b', 'image/png')]);
    fixture.componentRef.setInput('showCategories', true);
    fixture.detectChanges();
    const navigate = spyOn(TestBed.inject(Router), 'navigateByUrl').and.resolveTo(true);
    let closed = 0;
    component.close.subscribe(() => closed++);

    const links = () =>
      Array.from(fixture.nativeElement.querySelectorAll('ul a')) as HTMLAnchorElement[];
    expect(links().map((a) => a.getAttribute('href'))).toEqual([
      '/category/cats',
      '/category/dogs',
    ]);
    links()[1].querySelector('img')!.click();
    expect(closed).toBe(1);
    expect(navigate.calls.mostRecent().args[0].toString()).toBe('/category/dogs');

    component.move(1);
    fixture.detectChanges();
    expect(links().map((a) => a.getAttribute('href'))).toEqual(['/uncategorised']);
  });

  it('stays on an item until the slideshow is started', () => {
    create([item('a', 'image/png'), item('b', 'image/png')]);
    show(60_000);
    expect(component.index()).toBe(0);
  });

  it('moves through pictures, starts over at the end and adds no views', () => {
    create([item('a', 'image/png'), item('b', 'image/png')]);
    playButton().click();
    show(4_999);
    expect(component.index()).toBe(0);
    show(1);
    expect(component.index()).toBe(1);
    show(5_000);
    expect(component.index()).toBe(0);
    expect(moved).toEqual([]);
  });

  it('asks for more items near the end, also in a slideshow', () => {
    const items = (count: number) =>
      Array.from({ length: count }, (_, i) => item(`${i}`, 'image/png'));
    create(items(7));
    let asked = 0;
    component.nearEnd.subscribe(() => asked++);
    playButton().click();
    show(5_000);
    expect(asked).toBe(0);
    show(5_000);
    expect(asked).toBe(1);

    fixture.componentRef.setInput('items', items(14));
    for (let i = 0; i < 6; i++) show(5_000);
    expect(component.index()).toBe(8);
    expect(asked).toBe(1);
    show(5_000);
    expect(asked).toBe(2);
  });

  it('waits for a picture to load', () => {
    create([item('a', 'image/png'), item('b', 'image/png')]);
    playButton().click();
    show(5_000);
    component.timed.set(false);
    fixture.detectChanges();
    jasmine.clock().tick(60_000);
    expect(component.index()).toBe(1);
  });

  it('plays a video to its end, and only loops it outside a slideshow', () => {
    create([item('a', 'video/mp4'), item('b', 'image/png')]);
    const video = fixture.nativeElement.querySelector('video') as HTMLVideoElement;
    expect(video.loop).toBeTrue();

    playButton().click();
    fixture.detectChanges();
    expect(video.loop).toBeFalse();
    jasmine.clock().tick(60_000);
    expect(component.index()).toBe(0);

    video.dispatchEvent(new Event('ended'));
    expect(component.index()).toBe(1);
  });

  it('stops when paused, and restarts the time after moving by hand', () => {
    create([item('a', 'image/png'), item('b', 'image/png'), item('c', 'image/png')]);
    playButton().click();
    show(4_000);
    component.move(1);
    fixture.detectChanges();
    show(4_000);
    expect(component.index()).toBe(1);
    expect(moved).toEqual(['b']);

    component.togglePlaying();
    show(60_000);
    expect(component.index()).toBe(1);
  });

  it('remembers the time per picture', () => {
    create([item('a', 'image/png'), item('b', 'image/png')]);
    const select = fixture.nativeElement.querySelector('select') as HTMLSelectElement;
    expect(select.value).toBe('5');
    select.value = '10';
    select.dispatchEvent(new Event('change'));
    fixture.destroy();

    create([item('a', 'image/png'), item('b', 'image/png')]);
    expect(component.seconds()).toBe(10);
  });

  it('starts and stops with the space bar', () => {
    create([item('a', 'image/png'), item('b', 'image/png')]);
    document.dispatchEvent(new KeyboardEvent('keydown', { key: ' ' }));
    expect(component.playing()).toBeTrue();
    document.dispatchEvent(new KeyboardEvent('keydown', { key: ' ' }));
    expect(component.playing()).toBeFalse();
  });

  it('adds and removes a favourite, on the shared item too', async () => {
    const add = spyOn(MediaItemApi.prototype, 'addToFavourites').and.resolveTo();
    const remove = spyOn(MediaItemApi.prototype, 'removeFromFavourites').and.resolveTo();
    const [a, b] = [item('a', 'image/png'), item('b', 'image/png')];
    create([a, b]);
    const heart = fixture.nativeElement.querySelector('[aria-label="Favourite"]') as HTMLElement;
    const pressed = () => {
      fixture.detectChanges();
      return heart.getAttribute('aria-pressed');
    };
    expect(pressed()).toBe('false');

    heart.click();
    expect(pressed()).toBe('true');
    expect(a.favourite).toBeTrue();
    expect(add).toHaveBeenCalledOnceWith('a');
    component.move(1);
    expect(pressed()).toBe('false');
    component.move(-1);
    expect(pressed()).toBe('true');
    heart.click();
    expect(pressed()).toBe('false');
    expect(remove).toHaveBeenCalledOnceWith('a');
  });

  it('puts the heart back when changing it fails', async () => {
    spyOn(MediaItemApi.prototype, 'addToFavourites').and.rejectWith(new Error());
    const alert = spyOn(window, 'alert');
    const a = item('a', 'image/png');
    create([a]);
    await component.toggleFavourite();
    expect(component.favourite()).toBeFalse();
    expect(a.favourite).toBeFalse();
    expect(alert).toHaveBeenCalled();
  });

  it('has no slideshow for a single item', () => {
    create([item('a', 'image/png')]);
    expect(playButton()).toBeNull();
  });
});
