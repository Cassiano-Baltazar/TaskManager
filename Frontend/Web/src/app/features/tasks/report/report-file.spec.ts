import { TestBed } from '@angular/core/testing';
import { ReportFile } from './report-file';
import { bytes, fakeObjectUrls } from './testing';

describe('ReportFile', () => {
  let urls: ReturnType<typeof fakeObjectUrls>;
  let file: ReportFile;

  beforeEach(() => {
    urls = fakeObjectUrls();
    TestBed.configureTestingModule({ providers: [ReportFile] });
    file = TestBed.inject(ReportFile);
  });

  afterEach(() => {
    urls.restore();
    vi.restoreAllMocks();
  });

  it('keeps the bytes as a PDF, whatever the server called them', () => {
    expect(file.keep(bytes('<script>'))).toBe('blob:report-1');

    const blob = urls.create.mock.calls[0][0];
    expect([blob.type, blob.size]).toEqual(['application/pdf', 8]);
  });

  it('revokes the previous report when the next one is kept', () => {
    file.keep(bytes('one'));
    expect(urls.revoke).not.toHaveBeenCalled();

    file.keep(bytes('two'));

    expect(urls.revoke.mock.calls).toEqual([['blob:report-1']]);
  });

  it('revokes the last report when its owner goes away', () => {
    file.keep(bytes('one'));

    TestBed.resetTestingModule();

    expect(urls.revoke.mock.calls).toEqual([['blob:report-1']]);
  });

  it.each([
    [{} as Window, true],
    [null, false],
  ])('opens a new tab and tells whether the browser allowed it', (tab, opened) => {
    const open = vi.spyOn(window, 'open').mockReturnValue(tab);

    expect(file.show('blob:report-1')).toBe(opened);
    // Without noopener: with it, window.open always returns null.
    expect(open.mock.calls).toEqual([['blob:report-1', '_blank']]);
  });
});
