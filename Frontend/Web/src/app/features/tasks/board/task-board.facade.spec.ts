import { TestBed } from '@angular/core/testing';
import { API } from '../../../core/auth/testing';
import { ToastService } from '../../../shared/toast/toast.service';
import { UI_TEXTS } from '../../../shared/ui-texts';
import { TaskActionsFacade } from '../task-actions.facade';
import { SEARCH_DELAY_MS, TaskFilters } from '../task-filters';
import { TaskStatus } from '../task.model';
import { fail, task } from '../testing';
import { TaskBoardFacade } from './task-board.facade';
import { columnPage, setUpBoard, tasks } from './testing';

const { ToDo, Doing, Done } = TaskStatus;

describe('TaskBoardFacade', () => {
  let board: TaskBoardFacade;
  let filters: TaskFilters;
  let toast: ToastService;
  let api: ReturnType<typeof setUpBoard>;

  beforeEach(() => {
    api = setUpBoard();
    filters = TestBed.inject(TaskFilters);
    toast = TestBed.inject(ToastService);
  });

  afterEach(() => api.http.verify());

  const open = () => {
    board = api.open();
  };
  const column = (status: TaskStatus) => board.columns[status];
  const ids = (status: TaskStatus) => board.tasksOf(status).map(({ id }) => id);
  const totals = () => board.columns.map((each) => each.total());

  describe('columns', () => {
    it('loads 20 of each status, without the status filter of the list', () => {
      filters.setStatus(Done);
      open();

      for (const status of [ToDo, Doing, Done]) {
        const request = api.column(status);
        expect(request.request.params.get('pageSize')).toBe('20');
        expect(request.request.params.get('pageIndex')).toBe('1');
        request.flush(columnPage([]));
      }
      expect(filters.selection().status).toBeNull();
    });

    it('loads and fails each column on its own', () => {
      open();
      api.column(ToDo).flush(columnPage(tasks(2)));
      fail(api.column(Doing), 500, 'Database is down.');

      expect(column(ToDo).view()).toBe('tasks');
      expect(column(Doing).view()).toBe('failed');
      expect(column(Doing).failure()).toBe('Database is down.');
      expect(column(Done).view()).toBe('loading');
      expect(board.countText()).toBe('');

      api.column(Done).flush(columnPage([]));
      expect(column(Done).view()).toBe('empty');
      board.retry();
      api.answer(tasks(2), tasks(1, Doing, 3));
      expect(column(Doing).view()).toBe('tasks');
    });

    it('counts the three totals together, only when all are known', () => {
      open();
      api.column(ToDo).flush(columnPage(tasks(1), 12));
      api.column(Doing).flush(columnPage([], 3));
      expect(board.countText()).toBe('');
      api.column(Done).flush(columnPage([], 8));

      expect(board.countText()).toBe('23 tasks');
    });

    it('keeps the cards and shows a toast when a reload fails', () => {
      open();
      api.answer(tasks(1));

      board.reloadAfterChange({ taskId: null, focus: 'keep', lock: false });
      api.column(ToDo).error(new ProgressEvent('error'));
      api.column(Doing).flush(columnPage([]));
      api.column(Done).flush(columnPage([]));

      expect(ids(ToDo)).toEqual([1]);
      expect(toast.toast()).toMatchObject({ kind: 'error', text: UI_TEXTS['error.network'] });
    });

    it('goes back to the first 20, scrolled to the top, when search, priority or sort change', () => {
      open();
      api.column(ToDo).flush(columnPage(tasks(20), 30));
      api.column(Doing).flush(columnPage([]));
      api.column(Done).flush(columnPage([]));
      board.loadMore(ToDo);
      api.column(ToDo).flush(columnPage(tasks(10, ToDo, 21), 30));
      const resets = column(ToDo).scrollResets();

      filters.setSort('oldest');

      const request = api.column(ToDo);
      expect(request.request.params.get('pageSize')).toBe('20');
      expect(request.request.params.get('sortDirection')).toBe('asc');
      request.flush(columnPage(tasks(1)));
      expect(column(ToDo).scrollResets()).toBe(resets + 1);
      api.column(Doing).flush(columnPage([]));
      api.column(Done).flush(columnPage([]));
    });

    it('cancels an older call of a column, so a late answer never overwrites a newer one', () => {
      open();
      const first = api.column(ToDo);
      api.column(Doing).flush(columnPage([]));
      api.column(Done).flush(columnPage([]));

      filters.setPriority(2);

      expect(first.cancelled).toBe(true);
      api.answer(tasks(1));
    });
  });

  describe('load more', () => {
    const openWith = (total: number) => {
      open();
      api.column(ToDo).flush(columnPage(tasks(20), total));
      api.column(Doing).flush(columnPage([]));
      api.column(Done).flush(columnPage([]));
    };

    it('adds the next page of the status, without adding a task twice', () => {
      openWith(41);
      expect(column(ToDo).hasMore()).toBe(true);

      board.loadMore(ToDo);
      board.loadMore(ToDo);
      expect(column(ToDo).loadingMore()).toBe(true);
      const request = api.column(ToDo);
      expect(request.request.params.get('pageIndex')).toBe('2');
      // A task created meanwhile pushed the last one of page 1 to page 2.
      request.flush(columnPage(tasks(20, ToDo, 20), 42));

      expect(ids(ToDo)).toHaveLength(39);
      expect(column(ToDo).total()).toBe(42);
      expect(column(ToDo).loadingMore()).toBe(false);
      expect(board.focusRequest()).toEqual({ taskId: null, focus: 'keep' });
    });

    it('shows a toast and offers it again when it fails', () => {
      openWith(30);

      board.loadMore(ToDo);
      fail(api.column(ToDo), 500, 'Database is down.');

      expect(toast.toast()?.text).toBe('Database is down.');
      expect(column(ToDo).loadingMore()).toBe(false);
      expect(column(ToDo).hasMore()).toBe(true);
    });

    it.each([
      [2, '40'],
      [6, '100'],
    ])('reloads after a change as many as %i pages loaded (%s)', (pages, pageSize) => {
      openWith(200);
      for (let page = 2; page <= pages; page++) {
        board.loadMore(ToDo);
        api.column(ToDo).flush(columnPage(tasks(20, ToDo, page * 20 - 19), 200));
      }
      const resets = column(ToDo).scrollResets();

      board.reloadAfterChange({ taskId: null, focus: 'keep', lock: false });

      const request = api.column(ToDo);
      expect(request.request.params.get('pageSize')).toBe(pageSize);
      expect(request.request.params.get('pageIndex')).toBe('1');
      request.flush(columnPage(tasks(Number(pageSize)), 200));
      expect(column(ToDo).scrollResets()).toBe(resets);
      api.column(Doing).flush(columnPage([]));
      api.column(Done).flush(columnPage([]));

      board.loadMore(ToDo);
      expect(api.column(ToDo).request.params.get('pageIndex')).toBe(
        String(Number(pageSize) / 20 + 1),
      );
    });
  });

  describe('changes', () => {
    beforeEach(() => {
      open();
      api.answer(tasks(2));
    });

    it('keeps a task busy until the three columns are reloaded, then asks for the focus', () => {
      board.reloadAfterChange({ taskId: 1, focus: 'status', lock: true });
      api.column(ToDo).flush(columnPage([]));
      api.column(Doing).flush(columnPage([]));
      expect(board.isOutdated(1)).toBe(true);
      expect(board.focusRequest()).toBeNull();
      api.column(Done).flush(columnPage([]));

      expect(board.isOutdated(1)).toBe(false);
      expect(board.focusRequest()).toEqual({ taskId: 1, focus: 'status' });
    });

    it('selects the To do tab after a task is created', () => {
      board.selectTab(Done);

      board.reloadAfterChange({ taskId: null, focus: 'keep', lock: false });

      expect(board.tab()).toBe(ToDo);
      api.answer();
    });

    it('keeps the tab after a status change', () => {
      board.selectTab(Done);

      board.reloadAfterChange({ taskId: 1, focus: 'status', lock: true });

      expect(board.tab()).toBe(Done);
      api.answer();
    });
  });

  describe('drag', () => {
    const statusUrl = `${API}/tasks/1/status`;
    const dragged = () => task({ id: 1, status: ToDo });
    const before = () => ({ todo: ids(ToDo), doing: ids(Doing), totals: totals() });
    const original = { todo: [1, 2], doing: [3], totals: [2, 1, 0] };

    beforeEach(() => {
      open();
      api.answer(tasks(2), tasks(1, Doing, 3));
    });

    const drop = (target: TaskStatus | null) => {
      board.startDrag(dragged());
      board.endDrag(target);
    };

    it.each([
      [ToDo, Doing, true],
      [Doing, ToDo, true],
      [Doing, Done, true],
      [Done, Doing, true],
      [ToDo, Done, false],
      [Done, ToDo, false],
    ])('from %i to %i is allowed: %s', (from, to, allowed) => {
      board.startDrag(task({ status: from }));

      expect(board.dropTarget(to)).toBe(allowed ? 'allowed' : 'refused');
      expect(board.dropTarget(from)).toBeNull();
      board.cancelDrag();
      expect(board.dropTarget(to)).toBeNull();
    });

    it('moves the card to the top of the target column at once and sends the status', () => {
      const resets = column(Doing).scrollResets();

      drop(Doing);

      expect(before()).toEqual({ todo: [2], doing: [1, 3], totals: [1, 2, 0] });
      expect(board.tasksOf(Doing)[0].status).toBe(Doing);
      expect(column(Doing).scrollResets()).toBe(resets + 1);
      expect(TestBed.inject(TaskActionsFacade).isBusy(1)).toBe(true);
      const request = api.http.expectOne(statusUrl);
      expect(request.request.body).toEqual({ status: Doing });
      request.flush(task({ id: 1, status: Doing }));
      expect(toast.toast()?.text).toBe('Task moved to Doing.');
      api.answer(tasks(1, ToDo, 2), [task({ id: 1, status: Doing }), ...tasks(1, Doing, 3)]);
      expect(board.focusRequest()).toBeNull();
    });

    it.each([Done, ToDo, null])('sends nothing when dropped on %s', (target) => {
      drop(target);

      expect(before()).toEqual(original);
    });

    it('sends nothing after a cancel, even if the drag then ends over a column', () => {
      board.startDrag(dragged());
      expect(board.cancelDrag()).toBe(true);
      board.endDrag(Doing);

      expect(board.cancelDrag()).toBe(false);
      expect(before()).toEqual(original);
    });

    it('allows no other drag until the answer and the reload', () => {
      const other = task({ id: 2 });
      expect(board.canDrag(other)).toBe(true);

      drop(Doing);
      expect(board.canDrag(other)).toBe(false);
      api.http.expectOne(statusUrl).flush(task());
      expect(board.canDrag(other)).toBe(false);
      api.answer();

      expect(board.canDrag(other)).toBe(true);
    });

    it('does not drag a busy card', () => {
      TestBed.inject(TaskActionsFacade).advance(dragged());

      expect(board.canDrag(dragged())).toBe(false);
      expect(board.canDrag(task({ id: 2 }))).toBe(true);
      api.http.expectOne(statusUrl).flush(task());
      api.answer();
    });

    it.each([
      [409, 'Task is already "Doing".', 'Task is already "Doing".', true],
      [404, 'Task not found.', UI_TEXTS['error.notFound'], true],
      [500, 'Database is down.', 'Database is down.', false],
      [0, '', UI_TEXTS['error.network'], false],
    ])('takes the card back after a %i', (status, message, shown, reloads) => {
      drop(Doing);
      const request = api.http.expectOne(statusUrl);
      if (status === 0) request.error(new ProgressEvent('error'));
      else fail(request, status, message);

      expect(before()).toEqual(original);
      expect(toast.toast()).toMatchObject({ kind: 'error', text: shown });
      if (reloads) api.answer(tasks(2), tasks(1, Doing, 3));
      expect(board.focusRequest()).toBeNull();
    });

    it('does not take back a column that was reloaded meanwhile', () => {
      drop(Doing);
      board.reloadAfterChange({ taskId: 2, focus: 'keep', lock: false });
      api.answer([], tasks(3, Doing, 7));

      fail(api.http.expectOne(statusUrl), 500, 'x');

      expect(ids(Doing)).toEqual([7, 8, 9]);
    });

    describe('with a Load more answer while the status is being sent', () => {
      const columnsOf = { source: ToDo, target: Doing };

      it.each([
        ['source', 'before'],
        ['source', 'after'],
        ['target', 'before'],
        ['target', 'after'],
      ] as const)('of the %s, %s the 500, takes the card back once', (side, order) => {
        const status = columnsOf[side];
        board.reloadAfterChange({ taskId: null, focus: 'keep', lock: false });
        api.column(ToDo).flush(columnPage(tasks(2), side === 'source' ? 30 : 2));
        api.column(Doing).flush(columnPage(tasks(1, Doing, 3), side === 'target' ? 30 : 1));
        api.column(Done).flush(columnPage([]));
        const sent = totals();

        drop(Doing);
        board.loadMore(status);
        const more = api.column(status);
        const answerMore = () => more.flush(columnPage(tasks(1, status, 50), 30));
        const refuse = () => fail(api.http.expectOne(statusUrl), 500, 'x');
        if (order === 'before') [answerMore, refuse].forEach((step) => step());
        else [refuse, answerMore].forEach((step) => step());

        const added = (column: TaskStatus) => (column === status ? [50] : []);
        expect(ids(ToDo)).toEqual([1, 2, ...added(ToDo)]);
        expect(ids(Doing)).toEqual([3, ...added(Doing)]);
        expect(totals()).toEqual(sent);
      });
    });

    it('does not let an older answer take the card back while the status is being sent', () => {
      board.reloadAfterChange({ taskId: 2, focus: 'keep', lock: false });
      drop(Doing);

      api.answer(tasks(2), tasks(1, Doing, 3));

      expect(before()).toEqual({ todo: [2], doing: [1, 3], totals: [1, 2, 0] });
      api.http.expectOne(statusUrl).flush(task());
      api.answer(tasks(1, ToDo, 2), [task({ id: 1, status: Doing }), ...tasks(1, Doing, 3)]);
    });

    it('does not count twice a move the server already shows', () => {
      board.reloadAfterChange({ taskId: 2, focus: 'keep', lock: false });
      drop(Doing);

      api.answer(tasks(1, ToDo, 2), [...tasks(1, Doing, 3), task({ id: 1, status: Doing })]);

      expect(before()).toEqual({ todo: [2], doing: [1, 3], totals: [1, 2, 0] });
      api.http.expectOne(statusUrl).flush(task());
      api.answer();
    });

    it('keeps the card in its new column in each column whose reload fails', () => {
      drop(Doing);
      api.http.expectOne(statusUrl).flush(task());

      api.column(ToDo).error(new ProgressEvent('error'));
      api.column(Doing).flush(columnPage(tasks(1, Doing, 3)));
      api.column(Done).flush(columnPage([]));

      expect(before()).toEqual({ todo: [2], doing: [3], totals: [1, 1, 0] });
      board.retry();
      api.answer(tasks(2), tasks(1, Doing, 3));
      expect(before()).toEqual(original);
    });

    it.each([
      ['moved', [task({ id: 1, status: Doing }), ...tasks(1, Doing, 3)]],
      ['removed', tasks(1, Doing, 3)],
    ])('sends nothing when the task was %s by the time of the drop', (_, doing) => {
      board.reloadAfterChange({ taskId: 2, focus: 'keep', lock: false });
      board.startDrag(dragged());
      api.answer(tasks(1, ToDo, 2), doing);

      board.endDrag(Doing);

      expect(ids(ToDo)).toEqual([2]);
      expect(ids(Doing)).toEqual(doing.map(({ id }) => id));
      expect(totals()).toEqual([1, doing.length, 0]);
    });

    it('forgets the dragged move once it ends, so a later change does not block the drag', () => {
      drop(Doing);
      api.http.expectOne(statusUrl).flush(task());
      api.answer(tasks(1, ToDo, 2), [task({ id: 1, status: Doing })]);
      TestBed.tick();

      TestBed.inject(TaskActionsFacade).advance(task({ id: 1, status: Doing }));

      expect(board.canDrag(task({ id: 2 }))).toBe(true);
      api.http.expectOne(statusUrl).flush(task());
      api.answer();
    });

    /** Task 1 is dragged to Doing, the API accepts it, and no column can be reloaded. */
    const moveWithoutReload = () => {
      drop(Doing);
      api.http.expectOne(statusUrl).flush(task());
      [ToDo, Doing, Done].forEach((status) => api.column(status).error(new ProgressEvent('error')));
    };

    it('does not bring back an outdated move when a reload arrived before the rollback', () => {
      moveWithoutReload();
      TestBed.tick();
      board.startDrag(task({ id: 1, status: Doing }));
      board.endDrag(ToDo);
      board.reloadAfterChange({ taskId: 2, focus: 'keep', lock: false });
      api.answer(tasks(2), tasks(1, Doing, 3));

      fail(api.http.expectOne(statusUrl), 500, 'x');

      expect(before()).toEqual(original);
    });

    it('reloads a column that still holds a move, instead of asking for its next page', () => {
      board.reloadAfterChange({ taskId: null, focus: 'keep', lock: false });
      api.column(ToDo).flush(columnPage(tasks(2), 30));
      api.column(Doing).flush(columnPage([]));
      api.column(Done).flush(columnPage([]));
      moveWithoutReload();

      board.loadMore(ToDo);

      const request = api.column(ToDo);
      expect(request.request.params.get('pageIndex')).toBe('1');
      request.flush(columnPage(tasks(2, ToDo, 2), 29));
      board.loadMore(ToDo);
      expect(api.column(ToDo).request.params.get('pageIndex')).toBe('2');
    });

    it('holds an answer that arrives during a drag until the drag ends', () => {
      board.reloadAfterChange({ taskId: 2, focus: 'keep', lock: false });
      board.startDrag(dragged());
      api.answer(tasks(1, ToDo, 9));

      expect(ids(ToDo)).toEqual([1, 2]);
      board.cancelDrag();
      expect(ids(ToDo)).toEqual([9]);
    });
  });

  describe('period', () => {
    beforeEach(() => vi.useFakeTimers());
    afterEach(() => vi.useRealTimers());

    const byFinishDate = () => {
      open();
      api.answer(tasks(1), [], []);
      filters.setDateField('finished');
      filters.typeDay('from', '2026-12-01');
      vi.advanceTimersByTime(SEARCH_DELAY_MS);
    };

    it('is still applied when the board opens after the list', () => {
      filters.typeDay('from', '2026-12-01');
      vi.advanceTimersByTime(SEARCH_DELAY_MS);

      open();

      for (const status of [ToDo, Doing, TaskStatus.Done]) {
        expect(api.column(status).request.params.get('dateFrom')).toBe('2026-12-01');
      }
    });

    it('applies to the three columns, from their first 20', () => {
      byFinishDate();

      for (const status of [ToDo, Doing, TaskStatus.Done]) {
        const { params } = api.column(status).request;
        expect([params.get('dateFrom'), params.get('pageSize')]).toEqual(['2026-12-01', '20']);
      }
    });

    it('says in To do and Doing that only Done tasks have a finish date', () => {
      byFinishDate();
      api.answer();

      expect(board.columns.map((each) => each.emptyText())).toEqual([
        UI_TEXTS['period.onlyDone'],
        UI_TEXTS['period.onlyDone'],
        UI_TEXTS['noResults.title'],
      ]);
      expect(totals()).toEqual([0, 0, 0]);
    });

    it('keeps the usual texts by creation date', () => {
      open();
      api.answer();
      expect(column(ToDo).emptyText()).toBe(UI_TEXTS['board.emptyColumn']);

      filters.typeDay('from', '2026-12-01');
      vi.advanceTimersByTime(SEARCH_DELAY_MS);
      api.answer();

      expect(column(ToDo).emptyText()).toBe(UI_TEXTS['noResults.title']);
    });
  });
});
