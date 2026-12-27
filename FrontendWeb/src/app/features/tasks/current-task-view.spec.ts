import { DestroyRef, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { CurrentTaskView } from './current-task-view';
import { TaskChange, TaskView } from './task-view';

describe('CurrentTaskView', () => {
  const change: TaskChange = { taskId: 1, focus: 'status', lock: true };
  const view = (countText: string) => ({
    loading: signal(false),
    countText: signal(countText),
    focusRequest: signal(null),
    keptControl: 'edit' as const,
    isOutdated: vi.fn(() => true),
    reloadAfterChange: vi.fn(),
  });
  const destroyRef = () => {
    const callbacks: (() => void)[] = [];
    const ref = { onDestroy: (callback: () => void) => callbacks.push(callback) };
    return {
      ref: ref as unknown as DestroyRef,
      destroy: () => callbacks.forEach((callback) => callback()),
    };
  };
  let current: CurrentTaskView;

  beforeEach(() => {
    TestBed.configureTestingModule({ providers: [CurrentTaskView] });
    current = TestBed.inject(CurrentTaskView);
  });

  it('has nothing to show or reload without a view', () => {
    current.reloadAfterChange(change);

    expect([current.countText(), current.loading(), current.isOutdated(1)]).toEqual([
      '',
      false,
      false,
    ]);
  });

  it('stands for the last view shown, also when the one before is destroyed late', () => {
    const list: TaskView = view('2 tasks');
    const board = view('3 tasks');
    const listLife = destroyRef();
    const boardLife = destroyRef();
    current.show(list, listLife.ref);
    current.show(board, boardLife.ref);
    listLife.destroy();

    current.reloadAfterChange(change);

    expect(current.countText()).toBe('3 tasks');
    expect(board.reloadAfterChange).toHaveBeenCalledWith(change);

    boardLife.destroy();
    expect(current.countText()).toBe('');
  });
});
