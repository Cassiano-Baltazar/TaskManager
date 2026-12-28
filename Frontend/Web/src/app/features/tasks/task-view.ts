import { Signal, signal } from '@angular/core';
import { UI_TEXTS, format } from '../../shared/ui-texts';

/** Where the keyboard focus belongs once the view shows a change. */
export interface FocusRequest {
  readonly taskId: number | null;
  /**
   * The status action of the task, New task, wherever the focus already is (if lost, back to the task),
   * or nowhere: the drag of a card without the focus does not move it.
   */
  readonly focus: 'status' | 'newTask' | 'keep' | 'none';
  /** The control that had the focus, when a lost focus has to go back to that very one. */
  readonly control?: CardControl;
}

export interface TaskChange extends FocusRequest {
  /** Keeps the actions of the task disabled until the view is up to date. */
  readonly lock: boolean;
}

/** For a button that may disappear with its own click. */
export const KEEP_FOCUS: FocusRequest = { taskId: null, focus: 'keep' };

/** A control of a task card or row. */
export type CardControl = 'statusAction' | 'edit' | 'delete' | 'moveBack';

/** The view of the tasks on screen (list or board), as the toolbar and the changes of a task see it. */
export abstract class TaskView {
  abstract readonly loading: Signal<boolean>;
  abstract readonly countText: Signal<string>;
  /** Set when a reload that can lose the focus ends; a new object each time, so that it always acts. */
  abstract readonly focusRequest: Signal<FocusRequest | null>;
  /** The control of a task that takes back a focus lost on 'keep'. */
  abstract readonly keptControl: CardControl;

  abstract isOutdated(taskId: number): boolean;
  abstract reloadAfterChange(change: TaskChange): void;
}

/** What a view has to remember between a change of a task and the reload that shows it. */
export class PendingReload {
  private readonly outdated = signal<ReadonlySet<number>>(new Set());
  private awaitedFocus: FocusRequest | null = null;
  readonly focusRequest = signal<FocusRequest | null>(null);

  isOutdated(taskId: number): boolean {
    return this.outdated().has(taskId);
  }

  await({ taskId, focus, lock }: TaskChange): void {
    if (lock && taskId !== null) this.outdated.update((ids) => new Set(ids).add(taskId));
    this.awaitFocus({ taskId, focus });
  }

  awaitFocus(request: FocusRequest): void {
    if (request.focus !== 'none') this.awaitedFocus = request;
  }

  /** The view is up to date, or as up to date as it could get. */
  settle(): void {
    this.outdated.set(new Set());
    if (this.awaitedFocus) this.focusRequest.set({ ...this.awaitedFocus });
    this.awaitedFocus = null;
  }
}

export function countText(total: number | null): string {
  if (total === null) return '';
  return total === 1 ? UI_TEXTS['list.countOne'] : format(UI_TEXTS['list.count'], { count: total });
}
