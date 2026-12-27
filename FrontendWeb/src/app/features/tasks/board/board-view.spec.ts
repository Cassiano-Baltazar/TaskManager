import { DragDropRegistry } from '@angular/cdk/drag-drop';
import { TestBed } from '@angular/core/testing';
import { TaskStatus } from '../task.model';
import { fail, task } from '../testing';
import { BoardView } from './board-view';
import { TaskBoardFacade } from './task-board.facade';
import { setUpBoard, tasks } from './testing';

describe('BoardView', () => {
  let api: ReturnType<typeof setUpBoard>;

  beforeEach(() => {
    // jsdom has no media queries.
    vi.stubGlobal('matchMedia', () => ({
      matches: true,
      addEventListener: () => undefined,
      removeEventListener: () => undefined,
    }));
    api = setUpBoard();
  });

  afterEach(() => vi.unstubAllGlobals());

  const render = async () => {
    const fixture = TestBed.createComponent(BoardView);
    await fixture.whenStable();
    const host: HTMLElement = fixture.nativeElement;
    const board = fixture.debugElement.injector.get(TaskBoardFacade);
    const all = (selector: string) => Array.from(host.querySelectorAll(selector));
    return { fixture, host, board, all };
  };
  const escape = () =>
    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));

  it('names each column by its status, with its count once known', async () => {
    const { fixture, all } = await render();
    const labels = () => all('h2').map((heading) => heading.getAttribute('aria-label'));
    expect(labels()).toEqual(['To do', 'Doing', 'Done']);

    api.answer(tasks(2), tasks(1, TaskStatus.Doing, 3));
    await fixture.whenStable();

    expect(labels()).toEqual(['To do: 2 tasks', 'Doing: 1 task', 'Done: 0 tasks']);
  });

  it('cancels a drag by ending it as if the pointer were released, and only a drag', async () => {
    const { board } = await render();
    api.answer(tasks(1));
    let released = 0;
    TestBed.inject(DragDropRegistry).pointerUp.subscribe(() => released++);

    escape();
    expect(released).toBe(0);
    board.startDrag(task({ id: 1 }));
    escape();

    expect(released).toBe(1);
    expect(board.dragged()).toBeNull();
  });

  it('adds no live region, and puts a load failure under the column heading', async () => {
    const { fixture, host, all } = await render();
    expect(all('[role="status"]')).toHaveLength(0);

    [0, 1, 2].forEach((status) => fail(api.column(status), 500, 'Database is down.'));
    await fixture.whenStable();

    expect(host.querySelectorAll('h3')).toHaveLength(3);
    expect(all('h2')).toHaveLength(3);
  });
});
