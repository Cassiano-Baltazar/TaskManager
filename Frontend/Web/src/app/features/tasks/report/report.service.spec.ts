import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { API_BASE_URL } from '../../../core/api/api-url';
import { API } from '../../../core/auth/testing';
import { TaskPriority, TaskStatus } from '../task.model';
import { INITIAL_SELECTION } from '../task-query';
import { ReportService, TimeZone } from './report.service';
import { bytes } from './testing';

describe('ReportService', () => {
  let service: ReportService;
  let http: HttpTestingController;

  beforeEach(() => {
    TestBed.configureTestingModule({
      providers: [
        provideHttpClient(),
        provideHttpClientTesting(),
        { provide: API_BASE_URL, useValue: API },
        ReportService,
      ],
    });
    service = TestBed.inject(ReportService);
    http = TestBed.inject(HttpTestingController);
  });

  afterEach(() => http.verify());

  const report = (selection = INITIAL_SELECTION, zone = 'UTC') => {
    service.generate(selection, zone).subscribe();
    const request = http.expectOne((r) => r.url === `${API}/tasks/report`);
    request.flush(bytes('%PDF'));
    return request.request;
  };

  it('asks for the bytes of the report, without paging', () => {
    const request = report();

    expect(request.method).toBe('GET');
    expect(request.responseType).toBe('arraybuffer');
    expect(request.urlWithParams).toBe(
      `${API}/tasks/report?sortBy=created&sortDirection=desc&timeZone=UTC`,
    );
  });

  it('sends the search, filters and sort as the list does', () => {
    const request = report({
      ...INITIAL_SELECTION,
      search: 'C++ & more',
      status: TaskStatus.ToDo,
      priority: TaskPriority.High,
      sort: 'priorityLow',
    });

    expect(request.urlWithParams).toContain(
      'search=C%2B%2B%20%26%20more&status=0&priority=2&sortBy=priority&sortDirection=asc',
    );
  });

  it.each([
    ['America/Sao_Paulo', 'America%2FSao_Paulo'],
    ['Etc/GMT+3', 'Etc%2FGMT%2B3'],
  ])('encodes the time zone %s', (zone, encoded) => {
    expect(report(INITIAL_SELECTION, zone).urlWithParams).toContain(`timeZone=${encoded}`);
  });

  it('reads the time zones out of their envelope', () => {
    const zones: TimeZone[] = [{ name: 'UTC', offset: '+00:00' }];
    let received: readonly TimeZone[] = [];

    service.timeZones().subscribe((list) => (received = list));
    http.expectOne(`${API}/time-zones`).flush({ data: zones });

    expect(received).toEqual(zones);
  });
});
