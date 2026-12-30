import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { API_BASE_URL } from '../../core/api/api-url';
import { API } from '../../core/auth/testing';
import { TaskPriority, TaskStatus } from './task.model';
import { INITIAL_SELECTION, SortOption } from './task-query';
import { TaskService } from './task.service';
import { MACHINE_TIME_ZONE } from './task-zone';

describe('TaskService', () => {
  let service: TaskService;
  let http: HttpTestingController;

  beforeEach(() => {
    TestBed.configureTestingModule({
      providers: [
        provideHttpClient(),
        provideHttpClientTesting(),
        { provide: API_BASE_URL, useValue: API },
        { provide: MACHINE_TIME_ZONE, useValue: 'America/Sao_Paulo' },
      ],
    });
    service = TestBed.inject(TaskService);
    http = TestBed.inject(HttpTestingController);
  });

  afterEach(() => http.verify());

  const listUrl = (query = { ...INITIAL_SELECTION, pageIndex: 1 }) => {
    service.list(query).subscribe();
    const request = http.expectOne((r) => r.url === `${API}/tasks`);
    request.flush({});
    return request.request.urlWithParams;
  };

  it('asks for the first page, newest first, and omits empty filters', () => {
    expect(listUrl()).toBe(
      `${API}/tasks?sortBy=created&sortDirection=desc&pageIndex=1&pageSize=20`,
    );
  });

  it('sends the filters, including the value zero', () => {
    const url = listUrl({
      ...INITIAL_SELECTION,
      status: TaskStatus.ToDo,
      priority: TaskPriority.High,
      pageIndex: 3,
    });

    expect(url).toContain('status=0&priority=2');
    expect(url).toContain('pageIndex=3');
  });

  it('percent-encodes the search, with the plus sign as %2B', () => {
    const url = listUrl({ ...INITIAL_SELECTION, pageIndex: 1, search: 'C++ & a=b #1 50%' });

    expect(url).toContain('search=C%2B%2B%20%26%20a%3Db%20%231%2050%25&');
  });

  it.each<[SortOption, string]>([
    ['oldest', 'sortBy=created&sortDirection=asc'],
    ['priorityHigh', 'sortBy=priority&sortDirection=desc'],
    ['priorityLow', 'sortBy=priority&sortDirection=asc'],
    ['description', 'sortBy=description&sortDirection=asc'],
  ])('maps the sort option %s', (sort, expected) => {
    expect(listUrl({ ...INITIAL_SELECTION, pageIndex: 1, sort })).toContain(expected);
  });

  it('calls the task endpoints of the contract', () => {
    const draft = { description: 'Write', priority: TaskPriority.Medium };
    const calls: [() => void, string, string, unknown][] = [
      [() => service.get(42).subscribe(), 'GET', `${API}/tasks/42`, null],
      [() => service.create(draft).subscribe(), 'POST', `${API}/tasks`, draft],
      [() => service.update(42, draft).subscribe(), 'PUT', `${API}/tasks/42`, draft],
      [
        () => service.changeStatus(42, TaskStatus.Doing).subscribe(),
        'PATCH',
        `${API}/tasks/42/status`,
        { status: 1 },
      ],
      [() => service.delete(42).subscribe(), 'DELETE', `${API}/tasks/42`, null],
    ];

    for (const [call, method, url, body] of calls) {
      call();
      const { request } = http.expectOne(url);
      expect([request.method, request.body]).toEqual([method, body]);
    }
  });

  it('replaces a lone surrogate, which cannot be encoded, instead of failing', () => {
    expect(listUrl({ ...INITIAL_SELECTION, pageIndex: 1, search: 'a\uD800b' })).toContain(
      'search=a%EF%BF%BDb&',
    );
  });

  describe('period', () => {
    const december = { dateField: 'finished', from: '2026-12-01', to: '2026-12-31' } as const;
    const query = { ...INITIAL_SELECTION, period: december, pageIndex: 1 };
    const request = () => http.expectOne((r) => r.url === `${API}/tasks`);
    const refuse = (field: string) =>
      request().flush(
        { success: false, message: 'x', errors: [{ field, message: 'Refused.' }] },
        { status: 400, statusText: 'x' },
      );
    const zoneSent = () => {
      const sent = request();
      sent.flush({});
      return sent.request.params.get('timeZone');
    };

    it('sends the date, the days and the zone of the machine', () => {
      const url = listUrl(query);

      expect(url).toContain('dateField=finished&dateFrom=2026-12-01&dateTo=2026-12-31');
      expect(url).toContain('timeZone=America%2FSao_Paulo');
    });

    it('leaves out the day that is empty', () => {
      const url = listUrl({ ...query, period: { ...december, from: '' } });

      expect(url).toContain('dateTo=2026-12-31');
      expect(url).not.toContain('dateFrom');
    });

    it('sends none of the four parameters without a day', () => {
      const url = listUrl({ ...query, period: { ...december, from: '', to: '' } });

      expect(url).not.toMatch(/dateField|dateFrom|dateTo|timeZone/);
    });

    it('repeats a request once with UTC when the zone is not known, and keeps it', () => {
      const answered = vi.fn();
      service.list(query).subscribe(answered);
      refuse('timeZone');

      expect(zoneSent()).toBe('UTC');
      expect(answered).toHaveBeenCalledOnce();

      service.list(query).subscribe();
      expect(zoneSent()).toBe('UTC');
    });

    it('gives the error when UTC is refused too', () => {
      const failed = vi.fn();
      service.list(query).subscribe({ error: failed });
      refuse('timeZone');
      refuse('timeZone');

      expect(failed).toHaveBeenCalledOnce();
    });

    it('does not repeat for another error', () => {
      const failed = vi.fn();
      service.list(query).subscribe({ error: failed });
      refuse('dateFrom');

      expect(failed).toHaveBeenCalledOnce();
    });
  });
});
