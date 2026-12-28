import { TestBed } from '@angular/core/testing';
import { API } from '../../core/auth/testing';
import { TaskActionsFacade } from './task-actions.facade';
import { TaskButtons } from './task-buttons';
import { TaskEditorFacade } from './task-editor.facade';
import { TaskListFacade } from './task-list.facade';
import { page, setUpTaskFacades, task } from './testing';

describe('TaskButtons', () => {
  let api: ReturnType<typeof setUpTaskFacades>;

  beforeEach(() => {
    api = setUpTaskFacades();
    TestBed.inject(TaskActionsFacade);
    api.listRequest().flush(page());
  });

  const render = async () => {
    const fixture = TestBed.createComponent(TaskButtons);
    fixture.componentRef.setInput('task', task());
    await fixture.whenStable();
    const buttons = Array.from<HTMLButtonElement>(fixture.nativeElement.querySelectorAll('button'));
    return { fixture, buttons };
  };

  it('names Edit and Delete after their task', async () => {
    const { buttons } = await render();

    expect(buttons.map((button) => button.getAttribute('aria-label'))).toEqual([
      'Start',
      'Edit "Write the README"',
      'Delete "Write the README"',
    ]);
  });

  it.each([1, 2])(
    'sends a status change for the click number %i of a burst only when it is 1',
    async (detail) => {
      const { buttons } = await render();

      buttons[0].dispatchEvent(new MouseEvent('click', { detail }));

      api.http.match(`${API}/tasks/42/status`).forEach((request) => request.flush(null));
      expect(TestBed.inject(TaskListFacade).isOutdated(42)).toBe(detail === 1);
    },
  );

  it.each([true, false])('stops Enter from clicking only while it repeats (%s)', async (repeat) => {
    const { buttons } = await render();
    const enter = new KeyboardEvent('keydown', { key: 'Enter', repeat, cancelable: true });

    buttons[0].dispatchEvent(enter);

    expect(enter.defaultPrevented).toBe(repeat);
  });

  it('stays focusable while busy, and ignores clicks', async () => {
    const { fixture, buttons } = await render();
    buttons[0].click();
    await fixture.whenStable();

    buttons.forEach((button) => button.click());

    expect(
      buttons.map((button) => [button.disabled, button.getAttribute('aria-disabled')]),
    ).toEqual(Array(3).fill([false, 'true']));
    api.http.expectOne(`${API}/tasks/42/status`);
    expect(TestBed.inject(TaskEditorFacade).isOpen()).toBe(false);
    expect(TestBed.inject(TaskActionsFacade).pendingDelete()).toBeNull();
  });
});
