import { Directive, computed, inject, input } from '@angular/core';
import { TaskActionsFacade } from './task-actions.facade';
import { Task, TaskStatus } from './task.model';

/** A button that moves a task one step. Without a target, the step of the list (STATUS_ACTION). */
@Directive({
  selector: 'button[appStatusStep]',
  exportAs: 'appStatusStep',
  host: {
    '[attr.aria-disabled]': 'busy()',
    '(click)': 'step($event)',
    '(keydown.enter)': 'ignoreRepeat($event)',
  },
})
export class StatusStep {
  readonly task = input.required<Task>({ alias: 'appStatusStep' });
  readonly target = input<TaskStatus>();
  private readonly actions = inject(TaskActionsFacade);
  readonly busy = computed(() => this.actions.isBusy(this.task().id));

  /** The button becomes another action, so the second click of a double click would undo the first. */
  protected step({ detail }: MouseEvent): void {
    if (detail <= 1) this.actions.advance(this.task(), this.target());
  }

  /** For the same reason, a held Enter counts once. */
  protected ignoreRepeat(event: Event): void {
    if ((event as KeyboardEvent).repeat) event.preventDefault();
  }
}
