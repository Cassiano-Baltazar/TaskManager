import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { API_BASE_URL } from '../../../core/api/api-url';
import { API } from '../../../core/auth/testing';
import { ToastService } from '../../../shared/toast/toast.service';
import { UI_TEXTS } from '../../../shared/ui-texts';
import { NO_PERIOD } from '../period';
import { SEARCH_DELAY_MS, TaskFilters } from '../task-filters';
import { MACHINE_TIME_ZONE } from '../task-zone';
import { TaskPriority, TaskStatus } from '../task.model';
import { ReportFile } from './report-file';
import { ReportFacade } from './report.facade';
import { ReportService } from './report.service';
import { bytes, failReport, fakeObjectUrls } from './testing';
import type { MockInstance } from 'vitest';

const ZONES = [
  { name: 'America/Sao_Paulo', offset: '-03:00' },
  { name: 'Europe/Lisbon', offset: '+00:00' },
  { name: 'UTC', offset: '+00:00' },
];
const LIMIT =
  'The report is limited to 1000 tasks. Use the search or the filters to narrow it down, and try again.';

describe('ReportFacade', () => {
  let facade: ReportFacade;
  let http: HttpTestingController;
  let urls: ReturnType<typeof fakeObjectUrls>;
  let open: MockInstance<typeof window.open>;

  function setUp(machineZone = 'America/Sao_Paulo'): void {
    TestBed.configureTestingModule({
      providers: [
        provideHttpClient(),
        provideHttpClientTesting(),
        { provide: API_BASE_URL, useValue: API },
        { provide: MACHINE_TIME_ZONE, useValue: machineZone },
        TaskFilters,
        ReportService,
        ReportFile,
        ReportFacade,
      ],
    });
    http = TestBed.inject(HttpTestingController);
    facade = TestBed.inject(ReportFacade);
  }

  beforeEach(() => {
    urls = fakeObjectUrls();
    open = vi.spyOn(window, 'open').mockReturnValue({} as Window);
  });

  afterEach(() => {
    urls.restore();
    vi.restoreAllMocks();
    vi.useRealTimers();
  });

  const zonesRequest = () => http.expectOne(`${API}/time-zones`);
  const sendZones = (zones = ZONES) => zonesRequest().flush({ data: zones });
  const reportRequest = () => http.expectOne((r) => r.url === `${API}/tasks/report`);
  const generate = () => {
    facade.generate();
    return reportRequest();
  };
  const ready = () => {
    setUp();
    sendZones();
  };
  const names = () => facade.zoneOptions().map((option) => option.name);

  describe('options', () => {
    it('start as a copy of the task screen, with the search as typed', () => {
      vi.useFakeTimers();
      ready();
      const screen = TestBed.runInInjectionContext(() => new TaskFilters());
      screen.setStatus(TaskStatus.Done);
      screen.setPriority(TaskPriority.High);
      screen.setSort('oldest');
      screen.typeSearch(' readme ');

      facade.start(screen);

      expect(facade.filters.searchText()).toBe('readme');
      expect(generate().request.urlWithParams).toContain(
        'search=readme&status=2&priority=2&sortBy=created&sortDirection=asc',
      );
    });

    it('never change the ones of the task screen', () => {
      ready();
      const screen = TestBed.runInInjectionContext(() => new TaskFilters());
      facade.start(screen);

      facade.setSearch('other');
      facade.setStatus(TaskStatus.Doing);
      facade.setPriority(TaskPriority.Low);
      facade.setSort('description');

      expect(screen.searchText()).toBe('');
      expect(screen.selection()).toEqual({
        search: '',
        status: null,
        priority: null,
        sort: 'newest',
        period: NO_PERIOD,
      });
      expect(generate().request.urlWithParams).toContain(
        'search=other&status=1&priority=0&sortBy=description',
      );
    });
  });

  describe('time zone', () => {
    it("shows the machine's zone, disabled, until the list arrives", () => {
      setUp();

      expect([facade.zonesLoading(), facade.zone(), names()]).toEqual([
        true,
        'America/Sao_Paulo',
        ['America/Sao_Paulo'],
      ]);
      expect(facade.zoneNotFound()).toBe(false);
      zonesRequest();
    });

    it("selects the machine's zone and labels each zone with its offset", () => {
      ready();

      expect([facade.zonesLoading(), facade.zone()]).toEqual([false, 'America/Sao_Paulo']);
      expect(facade.zoneOptions()[0].label).toBe('America/Sao_Paulo (UTC-03:00)');
      expect(facade.zoneNotFound()).toBe(false);
    });

    it.each(['Etc/Unknown', ''])(
      'selects UTC and says so when the machine zone "%s" is not in the list, until one is chosen',
      (machineZone) => {
        setUp(machineZone);
        sendZones();

        expect([facade.zone(), facade.zoneNotFound()]).toEqual(['UTC', true]);
        facade.setZone('Europe/Lisbon');
        expect([facade.zone(), facade.zoneNotFound()]).toEqual(['Europe/Lisbon', false]);
      },
    );

    it("offers the machine's zone and UTC, without offsets, when the list fails", () => {
      setUp();

      zonesRequest().error(new ProgressEvent('error'));

      expect(facade.zonesLoading()).toBe(false);
      expect(facade.zoneOptions()).toEqual([
        { name: 'America/Sao_Paulo', label: 'America/Sao_Paulo' },
        { name: 'UTC', label: 'UTC' },
      ]);
      expect(facade.zone()).toBe('America/Sao_Paulo');
      expect(facade.banner()).toBeNull();
      expect(generate().request.urlWithParams).toContain('timeZone=America%2FSao_Paulo');
    });

    it('offers UTC alone when the list fails and the machine zone is unknown', () => {
      setUp('');

      zonesRequest().error(new ProgressEvent('error'));

      expect([names(), facade.zone(), facade.zoneNotFound()]).toEqual([['UTC'], 'UTC', true]);
    });
  });

  describe('generating', () => {
    it('sends the search without the spaces around it', () => {
      ready();
      facade.setSearch('  readme  ');

      expect(generate().request.params.get('search')).toBe('readme');
    });

    it('asks once while a report is on its way, and focuses Generate', () => {
      ready();

      facade.generate();
      facade.generate();

      reportRequest();
      expect(facade.generating()).toBe(true);
      expect(facade.focusRequest()).toEqual({ target: 'generate' });
    });

    it('opens the PDF in a new tab and confirms it with a toast', () => {
      ready();

      generate().flush(bytes('%PDF'));

      expect(open.mock.calls).toEqual([['blob:report-1', '_blank']]);
      expect(TestBed.inject(ToastService).toast()?.text).toBe('Report generated.');
      expect([facade.generating(), facade.banner()]).toEqual([false, null]);
      expect(facade.focusRequest()).toEqual({ target: 'generate' });
    });

    it('offers a link instead of the toast when the browser blocks the tab', () => {
      open.mockReturnValue(null);
      ready();

      generate().flush(bytes('%PDF'));

      expect(facade.banner()).toEqual({
        kind: 'warning',
        text: 'Your browser blocked the new tab.',
        pdfUrl: 'blob:report-1',
      });
      expect(TestBed.inject(ToastService).toast()).toBeNull();
      expect(facade.focusRequest()).toEqual({ target: 'openPdf' });
    });

    it('abandons the call on Cancel, so a late PDF does not open', () => {
      ready();
      const request = generate();

      facade.cancel();

      expect(request.cancelled).toBe(true);
      expect([facade.generating(), facade.banner()]).toEqual([false, null]);
      expect(facade.focusRequest()).toEqual({ target: 'generate' });
      expect(open).not.toHaveBeenCalled();
    });

    it('abandons the call when the screen is left', () => {
      ready();
      const request = generate();

      TestBed.resetTestingModule();

      expect(request.cancelled).toBe(true);
    });
  });

  describe('failures', () => {
    it.each([
      [422, LIMIT, LIMIT],
      [400, 'Bad request.', 'Bad request.'],
      [
        500,
        'An unexpected error occurred. Please try again.',
        'An unexpected error occurred. Please try again.',
      ],
    ])('shows the API message of a %i in a banner', (status, message, shown) => {
      ready();
      facade.setSearch('kept');

      failReport(generate(), status, message);

      expect(facade.banner()).toEqual({ kind: 'error', text: shown });
      expect([facade.generating(), facade.filters.searchText()]).toEqual([false, 'kept']);
      expect(facade.focusRequest()).toEqual({ target: 'generate' });
    });

    it('shows the network text when the server cannot be reached', () => {
      ready();

      generate().error(new ProgressEvent('error'));

      expect(facade.banner()?.text).toBe(
        'Cannot reach the server. Check your connection and try again.',
      );
    });

    it.each([
      ['search', 'search'],
      ['status', 'status'],
      ['priority', 'priority'],
      ['sortBy', 'sort'],
      ['sortDirection', 'sort'],
      ['timeZone', 'timeZone'],
    ] as const)('puts the error of %s under its field and focuses it', (field, target) => {
      ready();

      failReport(generate(), 400, 'Validation failed.', [{ field, message: 'Refused.' }]);

      expect(facade.fieldErrors()).toEqual({ [target]: 'Refused.' });
      expect(facade.banner()).toBeNull();
      expect(facade.focusRequest()).toEqual({ target });
    });

    it('shows the error of a field the screen does not have in the banner', () => {
      ready();

      failReport(generate(), 400, 'Validation failed.', [{ field: 'x', message: 'Refused.' }]);

      expect(facade.banner()?.text).toBe('Refused.');
    });

    const changes: [string, () => void][] = [
      ['search', () => facade.setSearch('a')],
      ['status', () => facade.setStatus(TaskStatus.Done)],
      ['priority', () => facade.setPriority(TaskPriority.Low)],
      ['sort', () => facade.setSort('oldest')],
      ['time zone', () => facade.setZone('UTC')],
      ['next generation', () => facade.generate()],
    ];

    it.each(changes)('clears the banner on a change of %s', (_name, change) => {
      ready();
      failReport(generate(), 500, 'Failed.');
      expect(facade.banner()).not.toBeNull();

      change();

      expect(facade.banner()).toBeNull();
    });

    it.each(changes)('clears the field errors on a change of %s', (_name, change) => {
      ready();
      failReport(generate(), 400, 'Validation failed.', [{ field: 'search', message: 'No.' }]);
      expect(facade.fieldErrors()).toEqual({ search: 'No.' });

      change();

      expect(facade.fieldErrors()).toEqual({});
    });

    it.each<[string, typeof ZONES, object]>([
      ['changes', ZONES.slice(1), {}],
      ['keeps', ZONES, { timeZone: 'Refused.' }],
    ])('when the list %s the zone, shows only the errors that still apply', (_name, list, left) => {
      setUp();
      const zones = zonesRequest();
      failReport(generate(), 400, 'Validation failed.', [
        { field: 'timeZone', message: 'Refused.' },
      ]);

      zones.flush({ data: list });

      expect(facade.fieldErrors()).toEqual(left);
    });
  });

  describe('period', () => {
    const screenWith = (from: string | null, to: string | null) => {
      const screen = TestBed.runInInjectionContext(() => new TaskFilters());
      screen.setDateField('finished');
      screen.typeDay('from', from);
      screen.typeDay('to', to);
      return screen;
    };
    const filled = (from: string, to: string) => {
      vi.useFakeTimers();
      ready();
      const screen = screenWith(from, to);
      vi.advanceTimersByTime(SEARCH_DELAY_MS);
      return screen;
    };

    it('copies what is on screen, even still waiting, and sends its own zone', () => {
      vi.useFakeTimers();
      ready();

      facade.start(screenWith('2026-12-01', '2026-12-31'));

      const url = generate().request.urlWithParams;
      expect(url).toContain('dateField=finished&dateFrom=2026-12-01&dateTo=2026-12-31');
      expect(url).toContain('timeZone=America%2FSao_Paulo');
    });

    it('sends no period without a day, and keeps its zone', () => {
      ready();
      facade.setDateField('finished');

      const url = generate().request.urlWithParams;

      expect(url).not.toMatch(/dateField|dateFrom|dateTo/);
      expect(url).toContain('timeZone=');
    });

    it.each([
      ['2026-12-20', '2026-12-01', 'dateFrom', 'validation.periodOrder'],
      ['2026-12-01', '2100-01-01', 'dateTo', 'validation.periodEnd'],
    ] as const)(
      'copies a wrong period from %s to %s, asks for nothing and focuses %s',
      (from, to, target, text) => {
        ready();

        facade.start(screenWith(from, to));
        expect(facade.periodProblem()!.messages).toEqual([UI_TEXTS[text]]);
        facade.generate();

        expect(facade.focusRequest()).toEqual({ target });
        expect(facade.generating()).toBe(false);
        http.expectNone((r) => r.url === `${API}/tasks/report`);
      },
    );

    it('generates with a period still waiting, without waiting for it', () => {
      ready();
      facade.setDay('from', '2026-12-01');

      expect(generate().request.params.get('dateFrom')).toBe('2026-12-01');
    });

    it('keeps the last valid period while a day is half typed', () => {
      const screen = filled('2026-12-01', '2026-12-31');
      facade.start(screen);

      facade.setDay('to', null);

      expect(generate().request.params.get('dateTo')).toBe('2026-12-31');
    });

    it('does not change the period of the task screen', () => {
      const screen = filled('2026-12-01', '');
      facade.start(screen);

      facade.setDay('from', '2025-01-01');
      facade.clearDay('to');

      expect(screen.selection().period.from).toBe('2026-12-01');
    });

    it.each(['dateFrom', 'dateTo', 'dateField'] as const)(
      'puts the error of %s under its field, focuses it and clears it on a change',
      (field) => {
        ready();

        failReport(generate(), 400, 'Validation failed.', [{ field, message: 'Refused.' }]);

        expect(facade.fieldErrors()).toEqual({ [field]: 'Refused.' });
        expect(facade.focusRequest()).toEqual({ target: field });
        if (field !== 'dateField') {
          expect(facade.periodProblem()).toEqual({
            from: field === 'dateFrom',
            to: field === 'dateTo',
            messages: ['Refused.'],
          });
        }

        facade.clearDay('from');
        expect(facade.fieldErrors()).toEqual({});
      },
    );
  });
});
