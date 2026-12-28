import { moveFocus } from './task-focus';

describe('moveFocus', () => {
  let root: HTMLElement;

  beforeEach(() => {
    root = document.createElement('div');
    root.innerHTML = `
      <button data-new-task id="hidden-new">New task</button>
      <button data-new-task id="new">New task</button>
      <input id="search" />
      <div data-task-id="42"><button data-status-action id="status">Start</button><button id="edit" data-edit>Edit</button></div>`;
    document.body.append(root);
    // jsdom has no layout: every element but the one of the other layout has a box.
    for (const element of Array.from(root.querySelectorAll<HTMLElement>('*'))) {
      const boxes = element.id === 'hidden-new' ? 0 : 1;
      element.getClientRects = () => ({ length: boxes }) as DOMRectList;
    }
  });

  afterEach(() => root.remove());

  const element = (id: string) => root.querySelector<HTMLElement>(`#${id}`)!;
  const focused = () => document.activeElement?.id ?? '';

  it('moves from a button of the task to its status action', () => {
    element('edit').focus();

    moveFocus(root, { taskId: 42, focus: 'status' });

    expect(focused()).toBe('status');
  });

  it('goes to the visible New task after a delete', () => {
    element('edit').focus();

    moveFocus(root, { taskId: 42, focus: 'newTask' });

    expect(focused()).toBe('new');
  });

  it.each(['status', 'keep'] as const)(
    'goes to New task when the task left the list (%s)',
    (focus) => {
      moveFocus(root, { taskId: 7, focus });

      expect(focused()).toBe('new');
    },
  );

  it('keeps the focus where it is after an edit', () => {
    element('edit').focus();

    moveFocus(root, { taskId: 42, focus: 'keep' });

    expect(focused()).toBe('edit');
  });

  it('gives a lost focus to the control the view keeps it on', () => {
    moveFocus(root, { taskId: 42, focus: 'keep' }, 'edit');

    expect(focused()).toBe('edit');
  });

  it('leaves a lost focus alone after a drag', () => {
    moveFocus(root, { taskId: 42, focus: 'none' });

    expect(focused()).toBe('');
  });

  it('never takes the focus from where the user moved it', () => {
    element('search').focus();

    moveFocus(root, { taskId: 7, focus: 'newTask' });

    expect(focused()).toBe('search');
  });
});
