import { ChangeDetectionStrategy, Component, ElementRef, effect, inject } from '@angular/core';
import { ListDatePipe } from '../../shared/date-format';
import { UI_TEXTS } from '../../shared/ui-texts';
import { PriorityChip, StatusChip } from './chips';
import { TaskButtons } from './task-buttons';
import { TaskListFacade } from './task-list.facade';

/** Desktop layout of the list. */
@Component({
  selector: 'app-task-table',
  imports: [ListDatePipe, PriorityChip, StatusChip, TaskButtons],
  templateUrl: './task-table.html',
  styleUrl: './task-table.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TaskTable {
  protected readonly list = inject(TaskListFacade);
  protected readonly texts = UI_TEXTS;

  constructor() {
    const host = inject<ElementRef<HTMLElement>>(ElementRef).nativeElement;
    effect(() => {
      this.list.pageIndex();
      host.scrollTop = 0;
    });
  }
}
