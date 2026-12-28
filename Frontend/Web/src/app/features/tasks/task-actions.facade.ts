import { DestroyRef, Injectable, computed, effect, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { finalize } from 'rxjs';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS, format } from '../../shared/ui-texts';
import { TaskFailures } from './task-failures';
import { FocusRequest, TaskView } from './task-view';
import { STATUS_ACTION, STATUS_LOOK, Task, TaskStatus } from './task.model';
import { TaskService } from './task.service';

/** A move already on screen: confirmed or taken back by the answer of the API. */
export interface ShownMove {
  confirm(): void;
  undo(): void;
}

/** Actions taken on a task of the list or the board: change status and delete. */
@Injectable()
export class TaskActionsFacade {
  private readonly service = inject(TaskService);
  private readonly view = inject(TaskView);
  private readonly toasts = inject(ToastService);
  private readonly failures = inject(TaskFailures);
  private readonly destroyRef = inject(DestroyRef);

  private readonly inFlight = signal<ReadonlySet<number>>(new Set());
  private readonly dragged = signal<number | null>(null);
  readonly pendingDelete = signal<Task | null>(null);
  readonly deleting = signal(false);
  readonly deleteQuestion = computed(() =>
    format(UI_TEXTS['delete.message'], { description: this.pendingDelete()?.description ?? '' }),
  );

  constructor() {
    // The dragged move ends with its answer and reload; the task may be busy again for other changes.
    effect(() => {
      const id = this.dragged();
      if (id !== null && !this.isBusy(id)) this.dragged.set(null);
    });
  }

  isBusy(id: number): boolean {
    return this.inFlight().has(id) || this.view.isOutdated(id);
  }

  /** Until a dragged move ends, with its answer and reload, no other card can be dragged. */
  isDragPending(): boolean {
    const id = this.dragged();
    return id !== null && this.isBusy(id);
  }

  advance(task: Task, target: TaskStatus = STATUS_ACTION[task.status].target): void {
    if (!this.isBusy(task.id)) this.changeStatus(task.id, target, 'status');
  }

  /** A move already shown on the board: it is taken back if the API refuses it. */
  moveByDrag(
    task: Task,
    target: TaskStatus,
    move: ShownMove,
    focus: 'status' | 'none' = 'none',
  ): void {
    if (this.isBusy(task.id)) return;
    this.dragged.set(task.id);
    this.changeStatus(task.id, target, focus, move);
  }

  askToDelete(task: Task): void {
    if (!this.isBusy(task.id)) this.pendingDelete.set(task);
  }

  cancelDelete(): void {
    if (!this.deleting()) this.pendingDelete.set(null);
  }

  confirmDelete(): void {
    const task = this.pendingDelete();
    if (!task || this.deleting()) return;
    this.deleting.set(true);
    this.service
      .delete(task.id)
      .pipe(
        finalize(() => {
          this.deleting.set(false);
          this.pendingDelete.set(null);
        }),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe({
        next: () => {
          this.toasts.success(UI_TEXTS['toast.deleted']);
          this.view.reloadAfterChange({ taskId: task.id, focus: 'newTask', lock: true });
        },
        error: (error: unknown) => this.failures.report(error, task.id),
      });
  }

  private changeStatus(
    taskId: number,
    target: TaskStatus,
    focus: FocusRequest['focus'],
    move?: ShownMove,
  ): void {
    this.inFlight.update((ids) => new Set(ids).add(taskId));
    this.service
      .changeStatus(taskId, target)
      .pipe(
        finalize(() => this.inFlight.update((ids) => without(ids, taskId))),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe({
        next: () => {
          this.toasts.success(
            format(UI_TEXTS['toast.status'], { status: STATUS_LOOK[target].label }),
          );
          move?.confirm();
          this.view.reloadAfterChange({ taskId, focus, lock: true });
        },
        error: (error: unknown) => {
          move?.undo();
          this.failures.report(error, taskId, focus === 'none' ? focus : 'keep');
        },
      });
  }
}

function without(ids: ReadonlySet<number>, id: number): ReadonlySet<number> {
  const rest = new Set(ids);
  rest.delete(id);
  return rest;
}
