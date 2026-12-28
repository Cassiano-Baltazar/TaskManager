import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  ElementRef,
  effect,
  inject,
} from '@angular/core';
import { StateBlock } from '../../shared/state-block/state-block';
import { UI_TEXTS } from '../../shared/ui-texts';
import { CurrentTaskView } from './current-task-view';
import { Pager } from './pager';
import { TaskCards } from './task-cards';
import { TaskEditorFacade } from './task-editor.facade';
import { TaskFilters } from './task-filters';
import { TaskListFacade } from './task-list.facade';
import { TaskTable } from './task-table';

/** The list: table or cards, their states and the pager. */
@Component({
  selector: 'app-task-list-view',
  imports: [Pager, StateBlock, TaskCards, TaskTable],
  providers: [TaskListFacade],
  templateUrl: './task-list-view.html',
  styleUrl: './task-list-view.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TaskListView {
  protected readonly list = inject(TaskListFacade);
  protected readonly filters = inject(TaskFilters);
  protected readonly editor = inject(TaskEditorFacade);
  protected readonly texts = UI_TEXTS;

  constructor() {
    inject(CurrentTaskView).show(this.list, inject(DestroyRef));
    const host = inject<ElementRef<HTMLElement>>(ElementRef).nativeElement;
    effect(() => {
      this.list.pageIndex();
      const scroller = host.parentElement;
      if (scroller) scroller.scrollTop = 0;
    });
  }
}
