import { TestBed } from '@angular/core/testing';
import { API } from '../../../core/auth/testing';
import { Task, TaskStatus } from '../task.model';
import { task } from '../testing';
import { BoardCard } from './board-card';
import { setUpBoard } from './testing';

describe('BoardCard', () => {
  let api: ReturnType<typeof setUpBoard>;

  beforeEach(() => (api = setUpBoard()));

  const render = async (changes: Partial<Task>) => {
    const fixture = TestBed.createComponent(BoardCard);
    fixture.componentRef.setInput('task', task(changes));
    await fixture.whenStable();
    const host: HTMLElement = fixture.nativeElement;
    const halves = Array.from(host.querySelectorAll('.card__half'));
    return { fixture, host, halves: halves.map((half) => half.textContent!.trim()) };
  };

  it.each([
    [TaskStatus.ToDo, ['', 'Start']],
    [TaskStatus.Doing, ['Move back', 'Complete']],
    [TaskStatus.Done, ['Reopen', '']],
  ])('puts each button of status %i on the side it sends the task to', async (status, expected) => {
    expect((await render({ status })).halves).toEqual(expected);
  });

  it('marks the status action of the new status to take the focus', async () => {
    const { host } = await render({ status: TaskStatus.Doing });

    expect(host.querySelector('[data-status-action]')!.textContent!.trim()).toBe('Complete');
    expect(host.dataset['taskId']).toBe('42');
  });

  it('shows when a Done task was finished, and when the others were created', async () => {
    const done = await render({ status: TaskStatus.Done, finished: '2026-12-27T10:00:00.000Z' });
    expect(done.host.querySelector('.card__date')!.textContent).toContain('Finished');

    const open = await render({ status: TaskStatus.Doing });
    expect(open.host.querySelector('.card__date')!.textContent).toContain('Created');
  });

  it('moves back once, and keeps its texts and buttons focusable while busy', async () => {
    const { fixture, host } = await render({ status: TaskStatus.Doing });
    const moveBack = host.querySelector<HTMLButtonElement>('.card__half button')!;

    moveBack.dispatchEvent(new MouseEvent('click', { detail: 2 }));
    moveBack.click();
    moveBack.click();
    await fixture.whenStable();

    const request = api.http.expectOne(`${API}/tasks/42/status`);
    expect(request.request.body).toEqual({ status: TaskStatus.ToDo });
    expect(moveBack.textContent!.trim()).toBe('Move back');
    expect([moveBack.disabled, moveBack.getAttribute('aria-disabled')]).toEqual([false, 'true']);
    expect(host.querySelector('.spinner')).not.toBeNull();
  });
});
