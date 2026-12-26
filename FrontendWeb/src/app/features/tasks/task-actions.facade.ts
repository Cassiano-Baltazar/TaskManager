import { DestroyRef, Injectable, computed, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { finalize } from 'rxjs';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS, format } from '../../shared/ui-texts';
import { TaskFailures } from './task-failures';
import { STATUS_ACTION, STATUS_LOOK, Task } from './task.model';
import { TaskListFacade } from './task-list.facade';
import { TaskService } from './task.service';

/** Actions taken on a task of the list: change status and delete. */
@Injectable()
export class TaskActionsFacade {
  private readonly service = inject(TaskService);
  private readonly list = inject(TaskListFacade);
  private readonly toasts = inject(ToastService);
  private readonly failures = inject(TaskFailures);
  private readonly destroyRef = inject(DestroyRef);

  private readonly inFlight = signal<ReadonlySet<number>>(new Set());
  readonly pendingDelete = signal<Task | null>(null);
  readonly deleting = signal(false);
  readonly deleteQuestion = computed(() =>
    format(UI_TEXTS['delete.message'], { description: this.pendingDelete()?.description ?? '' }),
  );

  isBusy(id: number): boolean {
    return this.inFlight().has(id) || this.list.isOutdated(id);
  }

  advance(task: Task): void {
    if (this.isBusy(task.id)) return;
    const { target } = STATUS_ACTION[task.status];
    this.inFlight.update((ids) => new Set(ids).add(task.id));
    this.service
      .changeStatus(task.id, target)
      .pipe(
        finalize(() => this.inFlight.update((ids) => without(ids, task.id))),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe({
        next: () => {
          this.toasts.success(
            format(UI_TEXTS['toast.status'], { status: STATUS_LOOK[target].label }),
          );
          this.list.reloadAfterChange({ taskId: task.id, focus: 'status', lock: true });
        },
        error: (error: unknown) => this.failures.report(error, task.id),
      });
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
          this.list.reloadAfterChange({ taskId: task.id, focus: 'newTask', lock: true });
        },
        error: (error: unknown) => this.failures.report(error, task.id),
      });
  }
}

function without(ids: ReadonlySet<number>, id: number): ReadonlySet<number> {
  const rest = new Set(ids);
  rest.delete(id);
  return rest;
}
