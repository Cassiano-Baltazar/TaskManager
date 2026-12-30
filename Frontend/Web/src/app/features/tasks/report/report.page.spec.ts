import { Location } from '@angular/common';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { API_BASE_URL } from '../../../core/api/api-url';
import { API } from '../../../core/auth/testing';
import { TaskFilters } from '../task-filters';
import { ReportFile } from './report-file';
import { MACHINE_TIME_ZONE } from '../task-zone';
import { ReportPage } from './report.page';
import { bytes, fakeObjectUrls } from './testing';
import type { MockInstance } from 'vitest';

describe('ReportPage', () => {
  let fixture: ComponentFixture<ReportPage>;
  let http: HttpTestingController;
  let back: MockInstance;
  let urls: ReturnType<typeof fakeObjectUrls>;
  let isDesktop = true;

  beforeAll(() => {
    // jsdom does not scroll.
    HTMLElement.prototype.scrollIntoView = () => undefined;
  });

  beforeEach(() => {
    urls = fakeObjectUrls();
    isDesktop = true;
    vi.stubGlobal('matchMedia', () => ({ matches: isDesktop }));
    TestBed.configureTestingModule({
      providers: [
        provideHttpClient(),
        provideHttpClientTesting(),
        { provide: API_BASE_URL, useValue: API },
        { provide: MACHINE_TIME_ZONE, useValue: 'Nowhere/Else' },
        TaskFilters,
        ReportFile,
      ],
    });
    http = TestBed.inject(HttpTestingController);
    back = vi.spyOn(TestBed.inject(Location), 'back').mockReturnValue();
  });

  afterEach(() => {
    urls.restore();
    fixture.nativeElement.remove();
    vi.unstubAllGlobals();
    vi.restoreAllMocks();
  });

  const host = () => fixture.nativeElement as HTMLElement;
  const find = <E extends HTMLElement = HTMLElement>(selector: string) =>
    host().querySelector<E>(selector)!;
  const button = (name: string) =>
    Array.from(host().querySelectorAll('button')).find(
      (candidate) =>
        (candidate.getAttribute('aria-label') ?? candidate.textContent!.trim()) === name,
    )!;
  const reportRequests = () => http.match((r) => r.url === `${API}/tasks/report`);

  async function open(): Promise<void> {
    fixture = TestBed.createComponent(ReportPage);
    document.body.append(fixture.nativeElement);
    await fixture.whenStable();
    http.expectOne(`${API}/time-zones`).flush({ data: [{ name: 'UTC', offset: '+00:00' }] });
    await fixture.whenStable();
  }

  const press = (target: EventTarget, key: string, init: KeyboardEventInit = {}) => {
    const event = new KeyboardEvent('keydown', { key, bubbles: true, cancelable: true, ...init });
    target.dispatchEvent(event);
    return event;
  };

  it('has a title, the hint and the labelled options', async () => {
    await open();

    expect(find('h1').textContent).toBe('Task report');
    expect(host().textContent).toContain('One PDF with every task that matches, up to 1000.');
    expect(Array.from(host().querySelectorAll('label'), (label) => label.textContent)).toEqual([
      'Search',
      'Status',
      'Priority',
      'Sort by',
      'Date',
      'From',
      'To',
      'Time zone',
    ]);
    expect(host().textContent).toContain('Your time zone was not found. Choose it in the list.');
  });

  it('focuses Search on the desktop and Back on the phone', async () => {
    await open();
    expect(document.activeElement).toBe(find('#report-search'));
    fixture.nativeElement.remove();

    isDesktop = false;
    await open();
    expect(document.activeElement).toBe(button('Back'));
  });

  it.each(['#report-search', '#report-status', '#report-sort'])(
    'generates on Enter in %s, once while the key is held',
    async (selector) => {
      await open();

      const first = press(find(selector), 'Enter');
      press(find(selector), 'Enter', { repeat: true });

      expect(first.defaultPrevented).toBe(true);
      expect(reportRequests().length).toBe(1);
    },
  );

  it('leaves Enter on a button to the button', async () => {
    await open();

    const event = press(button('Back'), 'Enter');

    expect(event.defaultPrevented).toBe(false);
    expect(reportRequests().length).toBe(0);
  });

  it('ignores the second click of a double click', async () => {
    await open();

    button('Generate PDF').dispatchEvent(new MouseEvent('click', { detail: 2 }));

    expect(reportRequests().length).toBe(0);
  });

  it('shows progress and Cancel while generating, and keeps Generate focused', async () => {
    await open();

    button('Generate PDF').click();
    await fixture.whenStable();

    const generate = button('Generating...');
    expect(generate.getAttribute('aria-disabled')).toBe('true');
    expect(document.activeElement).toBe(generate);
    expect(find('fieldset').hasAttribute('disabled')).toBe(true);
    expect(find('[role="status"]').textContent!.trim()).toBe('Generating...');
    expect(find('.spinner').getAttribute('aria-hidden')).toBe('true');
    expect(button('Cancel')).toBeTruthy();

    button('Cancel').click();
    await fixture.whenStable();

    expect(button('Cancel')).toBeUndefined();
    expect(document.activeElement).toBe(button('Generate PDF'));
    expect(find('[role="status"]').textContent!.trim()).toBe('');
  });

  it('cancels and stays on Escape while generating, and leaves on the next one', async () => {
    await open();
    button('Generate PDF').click();
    const [request] = reportRequests();

    const escape = press(document.body, 'Escape');

    // Otherwise the browser would also empty the search field.
    expect(escape.defaultPrevented).toBe(true);
    expect(request.cancelled).toBe(true);
    expect(back).not.toHaveBeenCalled();

    press(document.body, 'Escape', { repeat: true });
    expect(back).not.toHaveBeenCalled();
    press(document.body, 'Escape');
    expect(back).toHaveBeenCalledTimes(1);
  });

  it('goes back once, however often Back is pressed', async () => {
    await open();

    button('Back').click();
    button('Back').click();
    press(document.body, 'Escape');

    expect(back).toHaveBeenCalledTimes(1);
  });

  it('shows the link of a blocked tab in the banner and focuses it', async () => {
    vi.spyOn(window, 'open').mockReturnValue(null);
    await open();

    button('Generate PDF').click();
    reportRequests()[0].flush(bytes('%PDF'));
    await fixture.whenStable();

    const link = find<HTMLAnchorElement>('[role="alert"] a');
    expect([link.textContent!.trim(), link.getAttribute('href'), link.target]).toEqual([
      'Open PDF',
      'blob:report-1',
      '_blank',
    ]);
    expect(document.activeElement).toBe(link);
  });

  it('shows a field error under its field, linked to it, and focuses it', async () => {
    await open();
    button('Generate PDF').click();

    reportRequests()[0].flush(
      bytes('{"message":"Validation failed.","errors":[{"field":"timeZone","message":"No."}]}'),
      { status: 400, statusText: 'x' },
    );
    await fixture.whenStable();

    const zone = find('#report-zone');
    expect(document.activeElement).toBe(zone);
    expect(zone.getAttribute('aria-invalid')).toBe('true');
    const described = zone.getAttribute('aria-describedby')!.split(' ')[0];
    expect(find(`#${described}`).textContent!.trim()).toBe('No.');
  });

  describe('period', () => {
    const fill = async (selector: string, value: string) => {
      const field = find<HTMLInputElement>(selector);
      field.value = value;
      field.dispatchEvent(new Event('input'));
      await fixture.whenStable();
    };

    it('drops a date emptied with its clear button', async () => {
      await open();
      await fill('#report-period-from', '2026-12-01');
      await fill('#report-period-to', '2026-12-31');

      button('Clear From date').click();
      await fixture.whenStable();
      button('Generate PDF').click();

      const [{ request }] = reportRequests();
      expect([request.params.get('dateFrom'), request.params.get('dateTo')]).toEqual([
        null,
        '2026-12-31',
      ]);
    });

    it('sends the date chosen', async () => {
      await open();
      await fill('#report-period-from', '2026-12-01');
      const select = find<HTMLSelectElement>('#report-period-field');
      select.selectedIndex = 1;
      select.dispatchEvent(new Event('change'));
      await fixture.whenStable();

      button('Generate PDF').click();

      expect(reportRequests()[0].request.params.get('dateField')).toBe('finished');
    });

    it('offers no Clear filters', async () => {
      await open();

      await fill('#report-period-from', '2026-12-01');

      expect(button('Clear filters')).toBeUndefined();
    });

    it('generates on Enter in a date field', async () => {
      await open();
      await fill('#report-period-from', '2026-12-01');

      press(find('#report-period-from'), 'Enter');

      const [request] = reportRequests();
      expect(request.request.params.get('dateFrom')).toBe('2026-12-01');
    });

    it('focuses the first date in error on Generate PDF, and shows why', async () => {
      await open();
      await fill('#report-period-from', '2026-12-20');
      await fill('#report-period-to', '2026-12-01');

      button('Generate PDF').click();
      await fixture.whenStable();

      expect(reportRequests()).toEqual([]);
      expect(document.activeElement).toBe(find('#report-period-from'));
      expect(find('[role="alert"]').textContent).toContain(
        'End date must not be before the start date.',
      );
    });

    it('disables the dates while generating', async () => {
      vi.spyOn(window, 'open').mockReturnValue({} as Window);
      await open();
      await fill('#report-period-from', '2026-12-01');

      button('Generate PDF').click();
      await fixture.whenStable();

      expect(find('#report-period-from').matches(':disabled')).toBe(true);
      reportRequests()[0].flush(bytes('%PDF'));
    });
  });
});
