import { TestBed } from '@angular/core/testing';
import { VIEW_STORAGE_KEY, ViewMode } from './view-mode';

describe('ViewMode', () => {
  const create = () => {
    TestBed.configureTestingModule({ providers: [ViewMode] });
    return TestBed.inject(ViewMode);
  };

  beforeEach(() => localStorage.clear());
  // Specs share the storage: what stays here would fail the ones that expect it empty.
  afterEach(() => localStorage.clear());
  afterEach(() => vi.restoreAllMocks());

  it('is the list by default, and writes nothing', () => {
    expect(create().view()).toBe('list');
    expect(localStorage.length).toBe(0);
  });

  it.each([
    ['board', 'board'],
    ['list', 'list'],
    ['grid', 'list'],
  ])('reads the stored value %s as %s', (stored, view) => {
    localStorage.setItem(VIEW_STORAGE_KEY, stored);

    expect(create().view()).toBe(view);
  });

  it('writes the choice only when another view is pressed', () => {
    const mode = create();
    mode.select('list');
    expect(localStorage.length).toBe(0);

    mode.select('board');

    expect(localStorage.getItem('taskmanager.view')).toBe('board');
  });

  it('works with a storage that throws', () => {
    const blocked = () => {
      throw new DOMException('blocked', 'SecurityError');
    };
    vi.spyOn(Storage.prototype, 'getItem').mockImplementation(blocked);
    vi.spyOn(Storage.prototype, 'setItem').mockImplementation(blocked);

    const mode = create();
    mode.select('board');

    expect(mode.view()).toBe('board');
  });
});
