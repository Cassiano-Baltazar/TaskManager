import { TestBed } from '@angular/core/testing';
import { API } from '../../core/auth/testing';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS } from '../../shared/ui-texts';
import { TaskStatus } from './task.model';
import { TaskActionsFacade } from './task-actions.facade';
import { TaskListFacade } from './task-list.facade';
import { fail, page, setUpTaskFacades, task } from './testing';

describe('TaskActionsFacade', () => {
  let actions: TaskActionsFacade;
  let toast: ToastService;
  let api: ReturnType<typeof setUpTaskFacades>;
  const statusUrl = `${API}/tasks/42/status`;
  const taskUrl = `${API}/tasks/42`;

  beforeEach(() => {
    api = setUpTaskFacades();
    actions = TestBed.inject(TaskActionsFacade);
    toast = TestBed.inject(ToastService);
    api.listRequest().flush(page());
  });

  afterEach(() => api.http.verify());

  it.each([
    [TaskStatus.ToDo, TaskStatus.Doing, 'Task moved to Doing.'],
    [TaskStatus.Doing, TaskStatus.Done, 'Task moved to Done.'],
    [TaskStatus.Done, TaskStatus.Doing, 'Task moved to Doing.'],
  ])('moves a task in status %i to %i and reloads', (from, to, message) => {
    actions.advance(task({ status: from }));

    const request = api.http.expectOne(statusUrl);
    expect(request.request.body).toEqual({ status: to });
    request.flush(task({ status: to }));

    expect(toast.toast()).toMatchObject({ kind: 'success', text: message });
    api.listRequest().flush(page());
  });

  it('ignores a second click until the list is reloaded', () => {
    actions.advance(task());
    actions.advance(task());
    api.http.expectOne(statusUrl).flush(task());

    expect(actions.isBusy(42)).toBe(true);
    actions.advance(task());
    api.listRequest().flush(page());

    expect(actions.isBusy(42)).toBe(false);
  });

  it.each([
    [409, 'Task is already "Done".', 'Task is already "Done".'],
    [404, 'Task not found.', UI_TEXTS['error.notFound']],
  ])('shows a toast and reloads after a %i', (status, message, shown) => {
    actions.advance(task());

    fail(api.http.expectOne(statusUrl), status, message);

    expect(toast.toast()).toMatchObject({ kind: 'error', text: shown });
    expect(actions.isBusy(42)).toBe(true);
    api.listRequest().flush(page());
    expect(actions.isBusy(42)).toBe(false);
    expect(TestBed.inject(TaskListFacade).focusRequest()).toEqual({ taskId: 42, focus: 'keep' });
  });

  it('shows a toast and leaves the list after a 500', () => {
    actions.advance(task());

    fail(api.http.expectOne(statusUrl), 500, 'An unexpected error occurred. Please try again.');

    expect(toast.toast()!.kind).toBe('error');
    expect(actions.isBusy(42)).toBe(false);
  });

  it('deletes only after the confirmation, once', () => {
    actions.askToDelete(task());
    expect(actions.deleteQuestion()).toBe(
      '"Write the README" will be permanently deleted. This cannot be undone.',
    );

    actions.confirmDelete();
    actions.confirmDelete();
    actions.cancelDelete();
    expect(actions.pendingDelete()).not.toBeNull();
    api.http.expectOne({ method: 'DELETE', url: taskUrl }).flush(null);

    expect(actions.pendingDelete()).toBeNull();
    expect(toast.toast()!.text).toBe(UI_TEXTS['toast.deleted']);
    api.listRequest().flush(page([]));
  });

  it('sends nothing when the confirmation is cancelled', () => {
    actions.askToDelete(task());
    actions.cancelDelete();
    actions.confirmDelete();

    expect(actions.pendingDelete()).toBeNull();
  });

  it('closes the dialog and shows the failure of a delete', () => {
    actions.askToDelete(task());
    actions.confirmDelete();

    api.http.expectOne(taskUrl).error(new ProgressEvent('error'));

    expect(actions.pendingDelete()).toBeNull();
    expect(toast.toast()!.text).toBe(UI_TEXTS['error.network']);
  });

  it('reloads when the deleted task no longer exists', () => {
    actions.askToDelete(task());
    actions.confirmDelete();

    fail(api.http.expectOne(taskUrl), 404);

    expect(toast.toast()!.text).toBe(UI_TEXTS['error.notFound']);
    api.listRequest().flush(page([]));
  });

  it.each(['success', 'failure'])(
    'keeps a deleted task busy until the reload ends with %s, and not on later reloads',
    (result) => {
      actions.askToDelete(task());
      actions.confirmDelete();
      api.http.expectOne(taskUrl).flush(null);
      const reload = api.listRequest();
      expect(actions.isBusy(42)).toBe(true);

      if (result === 'success') reload.flush(page([]));
      else fail(reload, 500);
      TestBed.inject(TaskListFacade).reload();

      expect(actions.isBusy(42)).toBe(false);
      api.listRequest().flush(page());
    },
  );

  it('asks for the focus on the status action after a change, and on New task after a delete', () => {
    const list = TestBed.inject(TaskListFacade);
    actions.advance(task());
    api.http.expectOne(statusUrl).flush(task());
    api.listRequest().flush(page());
    expect(list.focusRequest()).toEqual({ taskId: 42, focus: 'status' });

    actions.askToDelete(task());
    actions.confirmDelete();
    api.http.expectOne(taskUrl).flush(null);
    api.listRequest().flush(page([]));
    expect(list.focusRequest()).toEqual({ taskId: 42, focus: 'newTask' });
  });
});
