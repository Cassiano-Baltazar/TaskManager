import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { StatusStep } from './status-step';
import { STATUS_ACTION, Task } from './task.model';
import { TaskIconButtons } from './task-icon-buttons';

/** Status action, Edit and Delete of a row or a card of the list. */
@Component({
  selector: 'app-task-buttons',
  host: { '[attr.data-task-id]': 'task().id' },
  imports: [StatusStep, TaskIconButtons],
  templateUrl: './task-buttons.html',
  styles: `
    :host {
      display: flex;
      align-items: center;
      gap: var(--space-2);
    }
    .status-action {
      width: var(--width-status-action);
      margin-right: auto;
      padding: 0 var(--space-3);
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TaskButtons {
  readonly task = input.required<Task>();
  protected readonly statusAction = computed(() => STATUS_ACTION[this.task().status]);
}
