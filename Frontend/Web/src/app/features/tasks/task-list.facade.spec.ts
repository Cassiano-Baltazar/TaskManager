import { TestBed } from '@angular/core/testing';
import { ToastService } from '../../shared/toast/toast.service';
import { API } from '../../core/auth/testing';
import { UI_TEXTS } from '../../shared/ui-texts';
import { TaskStatus } from './task.model';
import { TaskActionsFacade } from './task-actions.facade';
import { SEARCH_DELAY_MS, TaskFilters } from './task-filters';
import { TaskListFacade } from './task-list.facade';
import { fail, page, setUpTaskFacades, task } from './testing';

describe('TaskListFacade', () => {
  let facade: TaskListFacade;
  let filters: TaskFilters;
  let toast: ToastService;
  let api: ReturnType<typeof setUpTaskFacades>;

  beforeEach(() => {
    vi.useFakeTimers();
    api = setUpTaskFacades();
    facade = TestBed.inject(TaskListFacade);
    filters = TestBed.inject(TaskFilters);
    toast = TestBed.inject(ToastService);
  });

  afterEach(() => {
    api.http.verify();
    vi.useRealTimers();
  });

  const answer = (result = page()) => api.listRequest().flush(result);
  const params = () => {
    const request = api.listRequest();
    request.flush(page());
    return request.request.params;
  };

  it('shows loading on the first load, then the list and its count', () => {
    expect(facade.view()).toBe('loading');

    answer();

    expect(facade.view()).toBe('list');
    expect(facade.countText()).toBe('1 task');
    expect(facade.loading()).toBe(false);
  });

  it('tells an empty database from a search without matches', () => {
    answer(page([]));
    expect(facade.view()).toBe('empty');

    filters.setStatus(TaskStatus.Done);
    answer(page([]));
    expect(facade.view()).toBe('noMatch');
    expect(facade.countText()).toBe('0 tasks');
  });

  it('shows the load failure only while there is no list, and can try again', () => {
    fail(api.listRequest(), 500, 'Database is down.');
    expect(facade.view()).toBe('failed');
    expect(facade.failure()).toBe('Database is down.');

    facade.reload();
    expect(facade.view()).toBe('loading');
    answer();
    expect(facade.view()).toBe('list');
  });

  it('keeps the list and raises a toast when a reload fails', () => {
    answer();

    facade.reload();
    api.listRequest().error(new ProgressEvent('error'));

    expect(facade.view()).toBe('list');
    expect(toast.toast()).toMatchObject({ kind: 'error', text: UI_TEXTS['error.network'] });
  });

  it('shows the first field message of a 400', () => {
    api.listRequest().flush(
      {
        message: 'Validation failed.',
        errors: [{ field: 'search', message: 'Search must be at most 100 characters.' }],
      },
      { status: 400, statusText: 'x' },
    );

    expect(facade.failure()).toBe('Search must be at most 100 characters.');
  });

  it('searches 400 ms after the last key, on page 1', () => {
    answer(page([task()], 1, 3));
    facade.nextPage();
    answer(page([task()], 2, 3));

    filters.typeSearch('rea');
    vi.advanceTimersByTime(399);
    filters.typeSearch('  readme ');
    vi.advanceTimersByTime(399);
    expect(api.listRequests()).toHaveLength(0);
    vi.advanceTimersByTime(1);

    const sent = params();
    expect([sent.get('search'), sent.get('pageIndex')]).toEqual(['readme', '1']);
  });

  it('searches at once on Enter and cancels the pending delay', () => {
    answer();
    filters.typeSearch('plan');

    filters.searchNow();

    expect(params().get('search')).toBe('plan');
    vi.advanceTimersByTime(1000);
    expect(api.listRequests()).toHaveLength(0);
  });

  it('cancels an older request, so a late answer never overwrites a newer one', () => {
    const first = api.listRequest();
    filters.setSort('oldest');

    expect(first.cancelled).toBe(true);
    answer();
  });

  it('clears search, status and priority but keeps the sort', () => {
    answer();
    filters.setSort('description');
    answer();
    filters.setStatus(TaskStatus.Doing);
    answer();
    filters.typeSearch('abc');
    expect(filters.hasFilters()).toBe(true);

    filters.clearFilters();

    const sent = params();
    expect([sent.get('search'), sent.get('status'), sent.get('sortBy')]).toEqual([
      null,
      null,
      'description',
    ]);
    expect(filters.searchText()).toBe('');
    expect(filters.hasFilters()).toBe(false);
    vi.advanceTimersByTime(1000);
  });

  it('counts the active status and priority filters only', () => {
    answer();
    expect(filters.filtersLabel()).toBe('Filters');

    filters.setStatus(TaskStatus.ToDo);
    answer();
    filters.typeSearch('x');

    expect(filters.filtersLabel()).toBe('Filters (1)');
    vi.advanceTimersByTime(400);
    answer();
  });

  it('keeps the filters when paging and does not go past the ends', () => {
    answer(page([task()], 1, 2));
    facade.previousPage();
    expect(api.listRequests()).toHaveLength(0);

    facade.nextPage();
    facade.nextPage();

    answer(page([task()], 2, 2));
    facade.nextPage();
    expect(api.listRequests()).toHaveLength(0);
    expect(facade.positionText()).toBe('Page 2 of 2');
  });

  it.each([
    [3, 2, '2'],
    [2, 0, '1'],
  ])('loads the last page when page %i comes back empty', (from, totalPages, expected) => {
    answer(page([task()], 1, 5));
    for (let index = 1; index < from; index++) {
      facade.nextPage();
      if (index < from - 1) answer(page([task()], index + 1, 5));
    }

    api.listRequest().flush(page([], from, totalPages));

    expect(params().get('pageIndex')).toBe(expected);
  });

  it('goes back to the loaded page when a page change fails', () => {
    answer(page([task()], 1, 3));
    facade.nextPage();

    fail(api.listRequest(), 500);
    facade.reload();

    expect(params().get('pageIndex')).toBe('1');
  });

  it('stays on page 1 when a new filter fails while a later page is shown', () => {
    answer(page([task()], 1, 3));
    facade.nextPage();
    answer(page([task()], 2, 3));

    filters.setStatus(TaskStatus.Done);
    fail(api.listRequest(), 500);
    facade.reload();

    expect(params().get('pageIndex')).toBe('1');
  });

  it.each(['clearFilters', 'retry'] as const)(
    'asks to keep the focus after %s, whose button goes away',
    (command) => {
      const run = () => (command === 'retry' ? facade.retry() : filters.clearFilters());
      answer();

      run();
      answer();

      const first = facade.focusRequest();
      expect(first).toEqual({ taskId: null, focus: 'keep' });

      run();
      answer();
      // A signal set to the same object would not move the focus again.
      expect(facade.focusRequest()).not.toBe(first);
    },
  );

  it('asks to keep the focus after a page change, which can hide the pager', () => {
    answer(page([task()], 1, 2));
    facade.nextPage();
    answer();

    expect(facade.focusRequest()).toEqual({ taskId: null, focus: 'keep' });
  });

  it.each(['success', 'failure'])(
    'locks a changed task until the reload ends with %s, then asks for the focus',
    (result) => {
      answer();

      facade.reloadAfterChange({ taskId: 42, focus: 'status', lock: true });
      expect(facade.isOutdated(42)).toBe(true);
      expect(facade.focusRequest()).toBeNull();
      if (result === 'success') answer();
      else fail(api.listRequest(), 500);

      expect(facade.isOutdated(42)).toBe(false);
      expect(facade.focusRequest()).toEqual({ taskId: 42, focus: 'status' });
      facade.reload();
      expect(facade.isOutdated(42)).toBe(false);
      answer();
    },
  );

  describe('period', () => {
    const fill = (from: string, to: string) => {
      filters.typeDay('from', from);
      filters.typeDay('to', to);
      vi.advanceTimersByTime(SEARCH_DELAY_MS);
    };

    it('reloads with the period after a Reopen, and says where the task went', () => {
      answer();
      filters.setDateField('finished');
      fill('2026-12-01', '');
      answer(page([task({ status: TaskStatus.Done })]));

      TestBed.inject(TaskActionsFacade).advance(task({ status: TaskStatus.Done }));
      api.http.expectOne(`${API}/tasks/42/status`).flush(task({ status: TaskStatus.Doing }));

      expect(toast.toast()?.text).toBe('Task moved to Doing.');
      expect(params().get('dateField')).toBe('finished');
    });

    it('goes back to page 1', () => {
      answer(page([task()], 1, 3));
      facade.nextPage();
      answer(page([task()], 2, 3));

      fill('2026-12-01', '');

      const sent = params();
      expect(sent.get('dateFrom')).toBe('2026-12-01');
      expect(sent.get('pageIndex')).toBe('1');
    });

    it('asks for nothing while wrong, and keeps the last one on the next change', () => {
      answer();
      fill('2026-12-01', '2026-12-31');
      answer();

      fill('2027-01-01', '2026-12-31');
      expect(api.listRequests()).toEqual([]);

      filters.setSort('oldest');
      expect(params().get('dateFrom')).toBe('2026-12-01');
    });

    it('drops the answer of an older period', () => {
      answer();
      fill('2026-12-01', '');
      const older = api.listRequest();

      fill('2026-12-02', '');

      expect(older.cancelled).toBe(true);
      answer();
    });

    it('does not take a failed page of one period as the page of another', () => {
      answer();
      fill('2026-12-01', '');
      answer(page([task()], 1, 3));
      facade.nextPage();
      answer(page([task()], 2, 3));
      fill('2026-12-02', '');
      fail(api.listRequest(), 500, 'x');

      facade.reload();

      expect(params().get('pageIndex')).toBe('1');
    });

    it('explains an empty result by finish date with another status', () => {
      answer();
      filters.setDateField('finished');
      filters.setStatus(TaskStatus.Doing);
      answer(page([]));
      expect(facade.noMatchMessage()).toBe(UI_TEXTS['noResults.message']);

      fill('2026-12-01', '');
      answer(page([]));

      expect(facade.view()).toBe('noMatch');
      expect(facade.noMatchMessage()).toBe(UI_TEXTS['period.onlyDone']);
    });

    it('keeps the usual message for Done, any status and the creation date', () => {
      answer();
      filters.setDateField('finished');
      fill('2026-12-01', '');
      answer(page([]));
      expect(facade.view()).toBe('noMatch');
      expect(facade.noMatchMessage()).toBe(UI_TEXTS['noResults.message']);

      filters.setStatus(TaskStatus.Done);
      answer(page([]));
      expect(facade.noMatchMessage()).toBe(UI_TEXTS['noResults.message']);

      filters.setStatus(TaskStatus.ToDo);
      answer(page([]));
      filters.setDateField('created');
      answer(page([]));
      expect(facade.noMatchMessage()).toBe(UI_TEXTS['noResults.message']);
    });
  });
});
