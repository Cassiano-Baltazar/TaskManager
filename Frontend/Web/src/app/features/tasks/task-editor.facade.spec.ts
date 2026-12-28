import { TestBed } from '@angular/core/testing';
import { API } from '../../core/auth/testing';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS } from '../../shared/ui-texts';
import { TaskPriority, TaskStatus } from './task.model';
import { TaskEditorFacade } from './task-editor.facade';
import { TaskListFacade } from './task-list.facade';
import { fail, page, setUpTaskFacades, task } from './testing';

describe('TaskEditorFacade', () => {
  let editor: TaskEditorFacade;
  let toast: ToastService;
  let api: ReturnType<typeof setUpTaskFacades>;
  const taskUrl = `${API}/tasks/42`;
  const statusUrl = `${API}/tasks/42/status`;

  beforeEach(() => {
    api = setUpTaskFacades();
    editor = TestBed.inject(TaskEditorFacade);
    toast = TestBed.inject(ToastService);
    api.listRequest().flush(page());
  });

  afterEach(() => api.http.verify());

  const description = () => editor.form.controls.description;
  const openDoing = (changes = {}) => {
    editor.openEdit(42);
    api.http.expectOne(taskUrl).flush(task({ status: TaskStatus.Doing, ...changes }));
  };

  it('opens a new task empty, with priority Low', () => {
    editor.openCreate();

    expect(editor.form.getRawValue()).toEqual({ description: '', priority: TaskPriority.Low });
    expect(editor.title()).toBe(UI_TEXTS['editor.titleNew']);
    expect(editor.canMoveBackBeShown()).toBe(false);
  });

  it('creates with the trimmed description, once, then closes and reloads', () => {
    editor.openCreate();
    description().setValue('  Plan the demo ');

    editor.save();
    editor.save();
    editor.close();

    expect(editor.isOpen()).toBe(true);
    expect(editor.form.disabled).toBe(true);
    const request = api.http.expectOne({ method: 'POST', url: `${API}/tasks` });
    expect(request.request.body).toEqual({ description: 'Plan the demo', priority: 0 });
    request.flush(task());
    expect(editor.isOpen()).toBe(false);
    expect(toast.toast()!.text).toBe(UI_TEXTS['toast.created']);
    api.listRequest().flush(page());
  });

  it('stays open with a banner when creating answers 404', () => {
    editor.openCreate();
    description().setValue('Plan the demo');
    editor.save();

    fail(api.http.expectOne(`${API}/tasks`), 404, 'Not found.');

    expect(editor.isOpen()).toBe(true);
    expect(editor.banner()).toBe('Not found.');
  });

  it('sends nothing while the description is invalid', () => {
    editor.openCreate();

    editor.save();

    expect(editor.descriptionMessage()).toBe('Description is required.');
  });

  it('shows no field error before the first submit', () => {
    editor.openCreate();

    expect(editor.descriptionMessage()).toBeNull();
  });

  it('loads the task from the API before editing it, and ignores the answer after closing', () => {
    editor.openEdit(42);
    expect(editor.loading()).toBe(true);
    const request = api.http.expectOne(taskUrl);

    editor.close();

    expect(request.cancelled).toBe(true);
    expect(editor.isOpen()).toBe(false);
  });

  it('updates the task and keeps the typed data on a failure', () => {
    openDoing();
    description().setValue('Changed');

    editor.save();
    fail(
      api.http.expectOne({ method: 'PUT', url: taskUrl }),
      500,
      'An unexpected error occurred. Please try again.',
    );

    expect(editor.banner()).toBe('An unexpected error occurred. Please try again.');
    expect(editor.form.enabled).toBe(true);
    expect(description().value).toBe('Changed');
    editor.save();
    api.http.expectOne(taskUrl).flush(task());
    expect(toast.toast()!.text).toBe(UI_TEXTS['toast.updated']);
    api.listRequest().flush(page());
  });

  it('shows the field errors of the API under their field', () => {
    openDoing();

    editor.save();
    api.http
      .expectOne(taskUrl)
      .flush(
        { message: 'Validation failed.', errors: [{ field: 'description', message: 'Bad text.' }] },
        { status: 400, statusText: 'x' },
      );

    expect(editor.descriptionMessage()).toBe('Bad text.');
    expect(editor.banner()).toBeNull();
  });

  it.each(['open', 'save', 'move back'])(
    'closes and reloads when the task is gone on %s',
    (step) => {
      editor.openEdit(42);
      if (step !== 'open') {
        api.http.expectOne(taskUrl).flush(task({ status: TaskStatus.Doing }));
        if (step === 'save') editor.save();
        else editor.moveBack();
      }

      fail(
        api.http.expectOne((r) => r.url.startsWith(taskUrl)),
        404,
      );

      expect(editor.isOpen()).toBe(false);
      expect(toast.toast()!.text).toBe(UI_TEXTS['error.notFound']);
      api.listRequest().flush(page());
    },
  );

  it.each([
    [500, 'An unexpected error occurred. Please try again.'],
    [0, UI_TEXTS['error.network']],
  ])('closes with a toast, and no reload, when loading fails with %i', (status, message) => {
    editor.openEdit(42);
    const request = api.http.expectOne(taskUrl);

    if (status) fail(request, status, message);
    else request.error(new ProgressEvent('error'));

    expect(editor.isOpen()).toBe(false);
    expect(toast.toast()).toEqual({ kind: 'error', text: message });
  });

  it('offers Move back only for a Doing task', () => {
    openDoing({ status: TaskStatus.Done });

    expect(editor.canMoveBackBeShown()).toBe(false);
  });

  it('disables Move back while there are unsaved edits', () => {
    openDoing();
    expect(editor.hasUnsavedChanges()).toBe(false);

    description().setValue('Changed');
    expect(editor.hasUnsavedChanges()).toBe(true);
    editor.moveBack();

    description().setValue('Write the README');
    expect(editor.hasUnsavedChanges()).toBe(false);
  });

  it('moves the task back to To do', () => {
    openDoing();

    editor.moveBack();
    editor.moveBack();
    expect(editor.movingBack()).toBe(true);
    expect(editor.form.disabled).toBe(true);
    const request = api.http.expectOne(statusUrl);
    expect(request.request.body).toEqual({ status: 0 });
    request.flush(task());

    expect(editor.isOpen()).toBe(false);
    expect(toast.toast()!.text).toBe('Task moved to To do.');
    api.listRequest().flush(page());
  });

  it('closes and reloads on a 409 of Move back', () => {
    openDoing();
    editor.moveBack();

    fail(api.http.expectOne(statusUrl), 409, 'Task is already "To do".');

    expect(editor.isOpen()).toBe(false);
    expect(toast.toast()!.text).toBe('Task is already "To do".');
    api.listRequest().flush(page());
  });

  it('stays open with a banner when Move back cannot reach the server', () => {
    openDoing();
    editor.moveBack();

    api.http.expectOne(statusUrl).error(new ProgressEvent('error'));

    expect(editor.isOpen()).toBe(true);
    expect(editor.banner()).toBe(UI_TEXTS['error.network']);
    expect(editor.form.enabled).toBe(true);
  });

  it('asks for the focus on the description when it is invalid', () => {
    editor.openCreate();

    editor.save();

    expect(editor.focusRequest()).toEqual({ target: 'description' });
  });

  it.each([
    ['description', 'description'],
    ['priority', 'save'],
  ])('after a save refused for %s asks for the focus on %s', (field, target) => {
    openDoing();
    editor.save();

    api.http
      .expectOne(taskUrl)
      .flush(
        { message: 'Validation failed.', errors: [{ field, message: 'Bad.' }] },
        { status: 400, statusText: 'x' },
      );

    expect(editor.focusRequest()).toEqual({ target });
  });

  it('asks for the focus on Move back when it fails, and forgets it on the next opening', () => {
    openDoing();
    editor.moveBack();

    fail(api.http.expectOne(statusUrl), 500);

    expect(editor.focusRequest()).toEqual({ target: 'moveBack' });
    editor.openCreate();
    expect(editor.focusRequest()).toBeNull();
  });

  it('locks the task after Move back, but not after an edit', () => {
    const list = TestBed.inject(TaskListFacade);
    openDoing();
    editor.save();
    api.http.expectOne(taskUrl).flush(task());
    expect(list.isOutdated(42)).toBe(false);
    api.listRequest().flush(page());

    openDoing();
    editor.moveBack();
    api.http.expectOne(statusUrl).flush(task());

    expect(list.isOutdated(42)).toBe(true);
    api.listRequest().flush(page());
  });
});
