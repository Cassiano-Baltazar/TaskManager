import { DestroyRef, Injectable, computed, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { ToastService } from '../../../shared/toast/toast.service';
import { STATUSES, Task, TaskStatus, canStep } from '../task.model';
import { ShownMove, TaskActionsFacade } from '../task-actions.facade';
import { TaskFilters } from '../task-filters';
import {
  KEEP_FOCUS,
  CardControl,
  PendingReload,
  TaskChange,
  TaskView,
  countText,
} from '../task-view';
import { TaskService } from '../task.service';
import { BoardColumn, ColumnCall } from './board-column';

export type DropTarget = 'allowed' | 'refused' | null;

interface Drag {
  readonly task: Task;
  /** The cards as they were when the drag started: an answer arriving meanwhile waits for its end. */
  readonly shown: readonly (readonly Task[])[];
}

/** Screen logic of the board: three columns, the phone tab and the moves by drag. */
@Injectable()
export class TaskBoardFacade implements TaskView {
  private readonly filters = inject(TaskFilters);
  private readonly actions = inject(TaskActionsFacade);
  private readonly toasts = inject(ToastService);
  private readonly pending = new PendingReload();
  private readonly drag = signal<Drag | null>(null);
  private readonly over = signal<TaskStatus | null>(null);

  /** In the order of the statuses, so a status is also the index of its column. */
  readonly columns: readonly BoardColumn[] = this.createColumns();
  readonly tab = signal(TaskStatus.ToDo);
  readonly dragged = computed(() => this.drag()?.task ?? null);
  readonly hovered = this.over.asReadonly();
  readonly loading = computed(() => this.columns.some((column) => column.loading()));
  readonly countText = computed(() => {
    const totals = this.columns.map((column) => column.total());
    const known = totals.filter((total) => total !== null);
    if (known.length < totals.length) return '';
    return countText(known.reduce((sum, total) => sum + total, 0));
  });
  readonly focusRequest = this.pending.focusRequest;
  readonly keptControl: CardControl = 'edit';

  constructor() {
    this.filters.dropStatus();
    this.filters.applied.pipe(takeUntilDestroyed()).subscribe(({ keepFocus }) => {
      if (keepFocus) this.pending.awaitFocus(KEEP_FOCUS);
      this.restart();
    });
    this.restart();
  }

  retry(): void {
    this.pending.awaitFocus(KEEP_FOCUS);
    this.restart();
  }

  loadMore(status: TaskStatus): void {
    this.columns[status].loadMore();
  }

  selectTab(status: TaskStatus): void {
    this.tab.set(status);
  }

  isOutdated(taskId: number): boolean {
    return this.pending.isOutdated(taskId);
  }

  reloadAfterChange(change: TaskChange): void {
    // Only a new task comes without an id, and it is a To do one.
    if (change.taskId === null) this.selectTab(TaskStatus.ToDo);
    this.pending.await(change);
    this.columns.forEach((column) => column.reload(this.filters.selection()));
  }

  tasksOf(status: TaskStatus): readonly Task[] {
    return this.drag()?.shown[status] ?? this.columns[status].tasks();
  }

  canDrag(task: Task): boolean {
    return !this.actions.isBusy(task.id) && !this.actions.isDragPending();
  }

  /** What a column is to the card being dragged; nothing without a drag, or for its own column. */
  dropTarget(status: TaskStatus): DropTarget {
    const task = this.dragged();
    if (!task || task.status === status) return null;
    return canStep(task.status, status) ? 'allowed' : 'refused';
  }

  startDrag(task: Task): void {
    this.drag.set({ task, shown: this.columns.map((column) => column.tasks()) });
  }

  dragOver(status: TaskStatus | null): void {
    if (this.drag()) this.over.set(status);
  }

  /**
   * The drop: false when nothing moved. A cancelled drag has no task anymore, so it sends nothing
   * wherever it ends. focused is the control of the card that had the keyboard focus, if any.
   */
  endDrag(target: TaskStatus | null, focused: CardControl | null = null): boolean {
    const dragged = this.dragged();
    this.cancelDrag();
    if (!dragged || target === null) return false;
    // As it is now: a reload during the drag may have moved or removed it, which cancels the drop.
    const task = this.columns[dragged.status].tasks().find(({ id }) => id === dragged.id);
    if (!task || !canStep(task.status, target) || !this.canDrag(task)) return false;
    const move = this.move(task, target);
    if (focused) {
      this.actions.moveByDrag(task, target, this.keepingFocus(task.id, focused, move), 'status');
    } else {
      this.actions.moveByDrag(task, target, move);
    }
    return true;
  }

  cancelDrag(): boolean {
    const wasDragging = this.drag() !== null;
    this.drag.set(null);
    this.over.set(null);
    return wasDragging;
  }

  private move(task: Task, target: TaskStatus): ShownMove {
    const leaving = this.columns[task.status].move(task.id, null);
    const arriving = this.columns[target].move(task.id, { ...task, status: target });
    return {
      confirm: () => {
        leaving.confirm();
        arriving.confirm();
      },
      undo: () => {
        leaving.undo();
        arriving.undo();
      },
    };
  }

  /** The focus goes with the card to its new column, and comes back with it if the API refuses. */
  private keepingFocus(taskId: number, focused: CardControl, move: ShownMove): ShownMove {
    this.pending.focusRequest.set({ taskId, focus: 'status' });
    return {
      confirm: () => move.confirm(),
      undo: () => {
        move.undo();
        this.pending.focusRequest.set({ taskId, focus: 'keep', control: focused });
      },
    };
  }

  private restart(): void {
    this.columns.forEach((column) => column.restart(this.filters.selection()));
  }

  private createColumns(): readonly BoardColumn[] {
    const service = inject(TaskService);
    const destroyRef = inject(DestroyRef);
    const events = {
      failed: (message: string) => this.toasts.error(message),
      settled: (call: ColumnCall) => this.settle(call),
    };
    return STATUSES.map((status) => new BoardColumn(status, service, events, destroyRef));
  }

  private settle(call: ColumnCall): void {
    // Load more goes away with the last page, and the focus with it.
    if (call === 'more') this.pending.awaitFocus(KEEP_FOCUS);
    if (!this.loading()) this.pending.settle();
  }
}
