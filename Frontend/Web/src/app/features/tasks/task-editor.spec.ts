import { ComponentFixture, TestBed } from '@angular/core/testing';
import { API } from '../../core/auth/testing';
import { TaskStatus } from './task.model';
import { TaskEditor } from './task-editor';
import { TaskEditorFacade } from './task-editor.facade';
import { page, setUpTaskFacades, task } from './testing';

describe('TaskEditor', () => {
  let fixture: ComponentFixture<TaskEditor>;
  let editor: TaskEditorFacade;
  let api: ReturnType<typeof setUpTaskFacades>;

  beforeAll(() => {
    HTMLDialogElement.prototype.showModal = () => undefined;
    HTMLDialogElement.prototype.close = () => undefined;
  });

  beforeEach(() => {
    api = setUpTaskFacades();
    editor = TestBed.inject(TaskEditorFacade);
    api.listRequest().flush(page());
  });

  const open = async (status: TaskStatus) => {
    editor.openEdit(42);
    fixture = TestBed.createComponent(TaskEditor);
    api.http.expectOne(`${API}/tasks/42`).flush(task({ status }));
    await fixture.whenStable();
  };

  const button = (text: string) =>
    Array.from<HTMLButtonElement>(fixture.nativeElement.querySelectorAll('button')).find(
      (candidate) => candidate.textContent!.trim() === text,
    );

  it.each([TaskStatus.ToDo, TaskStatus.Done])('has no Move back in status %i', async (status) => {
    await open(status);

    expect(button('Move back')).toBeUndefined();
  });

  it('offers Move back for a Doing task', async () => {
    await open(TaskStatus.Doing);

    expect(button('Move back')!.disabled).toBe(false);
  });

  it('disables Save and Cancel while saving', async () => {
    await open(TaskStatus.ToDo);

    editor.save();
    await fixture.whenStable();

    expect(button('Saving...')!.disabled).toBe(true);
    expect(button('Cancel')!.disabled).toBe(true);
    api.http.expectOne(`${API}/tasks/42`);
  });
});
