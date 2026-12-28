import { Injectable, computed, signal } from '@angular/core';

export type TaskViewName = 'list' | 'board';

export const VIEW_STORAGE_KEY = 'taskmanager.view';

/** The view chosen on this device. A browser that refuses its storage only forgets the choice. */
@Injectable()
export class ViewMode {
  private readonly current = signal<TaskViewName>(read());

  readonly view = this.current.asReadonly();
  readonly isBoard = computed(() => this.current() === 'board');

  select(view: TaskViewName): void {
    if (view === this.current()) return;
    this.current.set(view);
    try {
      localStorage.setItem(VIEW_STORAGE_KEY, view);
    } catch {
      // Nothing to do: the choice still holds until the page is closed.
    }
  }
}

function read(): TaskViewName {
  try {
    return localStorage.getItem(VIEW_STORAGE_KEY) === 'board' ? 'board' : 'list';
  } catch {
    return 'list';
  }
}
