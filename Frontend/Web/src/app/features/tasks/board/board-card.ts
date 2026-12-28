import { ChangeDetectionStrategy, Component, computed, inject, input } from '@angular/core';
import { formatListDate } from '../../../shared/date-format';
import { UI_TEXTS, format } from '../../../shared/ui-texts';
import { PriorityChip } from '../chips';
import { StatusStep } from '../status-step';
import { STATUS_ACTION, Task, TaskStatus } from '../task.model';
import { TaskActionsFacade } from '../task-actions.facade';
import { TaskIconButtons } from '../task-icon-buttons';

interface Step {
  readonly label: string;
  readonly target: TaskStatus;
  /** The button that takes the focus when the task arrives in this status. */
  readonly isStatusAction: boolean;
}

/** Content of a card of the board. */
@Component({
  selector: 'app-board-card',
  host: { '[attr.data-task-id]': 'task().id' },
  imports: [PriorityChip, StatusStep, TaskIconButtons],
  templateUrl: './board-card.html',
  styleUrl: './board-card.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class BoardCard {
  readonly task = input.required<Task>();
  private readonly actions = inject(TaskActionsFacade);

  protected readonly busy = computed(() => this.actions.isBusy(this.task().id));
  /** Left goes back, right goes forward: the side of the column the task goes to. */
  protected readonly steps = computed<readonly (Step | null)[]>(() => {
    const { status } = this.task();
    const action: Step = { ...STATUS_ACTION[status], isStatusAction: true };
    const moveBack: Step = {
      label: UI_TEXTS['editor.moveBack'],
      target: TaskStatus.ToDo,
      isStatusAction: false,
    };
    if (status === TaskStatus.ToDo) return [null, action];
    if (status === TaskStatus.Doing) return [moveBack, action];
    return [action, null];
  });
  protected readonly date = computed(() => {
    const { status, created, finished } = this.task();
    // A card just dragged to Done has no finished date until the reload.
    return status === TaskStatus.Done && finished
      ? format(UI_TEXTS['card.finished'], { date: formatListDate(finished) })
      : format(UI_TEXTS['card.created'], { date: formatListDate(created) });
  });

  /** A press on a button must not start a drag of the card. */
  protected keepFromDrag(event: Event): void {
    event.stopPropagation();
  }
}
