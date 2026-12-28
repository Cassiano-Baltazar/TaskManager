import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { formatListDate } from '../../shared/date-format';
import { UI_TEXTS, format } from '../../shared/ui-texts';
import { PriorityChip, StatusChip } from './chips';
import { Task } from './task.model';
import { TaskButtons } from './task-buttons';
import { TaskListFacade } from './task-list.facade';

/** Phone layout of the list. */
@Component({
  selector: 'app-task-cards',
  imports: [PriorityChip, StatusChip, TaskButtons],
  templateUrl: './task-cards.html',
  styleUrl: './task-cards.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TaskCards {
  protected readonly list = inject(TaskListFacade);

  protected dates({ created, finished }: Task): string {
    const createdText = format(UI_TEXTS['card.created'], { date: formatListDate(created) });
    if (!finished) return createdText;
    return `${createdText}  |  ${format(UI_TEXTS['card.finished'], { date: formatListDate(finished) })}`;
  }
}
