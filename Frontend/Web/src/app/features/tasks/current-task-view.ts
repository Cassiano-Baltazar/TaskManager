import { DestroyRef, Injectable, computed, signal } from '@angular/core';
import { CardControl, TaskChange, TaskView } from './task-view';

/** Stands for whichever view is on screen, so that a change sent from one reloads the other. */
@Injectable()
export class CurrentTaskView implements TaskView {
  private readonly view = signal<TaskView | null>(null);

  readonly loading = computed(() => this.view()?.loading() ?? false);
  readonly countText = computed(() => this.view()?.countText() ?? '');
  readonly focusRequest = computed(() => this.view()?.focusRequest() ?? null);

  get keptControl(): CardControl {
    return this.view()?.keptControl ?? 'statusAction';
  }

  show(view: TaskView, destroyRef: DestroyRef): void {
    this.view.set(view);
    destroyRef.onDestroy(() => {
      if (this.view() === view) this.view.set(null);
    });
  }

  isOutdated(taskId: number): boolean {
    return this.view()?.isOutdated(taskId) ?? false;
  }

  /** With no view yet, there is nothing to reload: the one that opens loads anew. */
  reloadAfterChange(change: TaskChange): void {
    this.view()?.reloadAfterChange(change);
  }
}
