import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  afterRenderEffect,
  effect,
  inject,
  viewChild,
} from '@angular/core';
import { Icon } from '../../shared/icon/icon';
import { StateBlock } from '../../shared/state-block/state-block';
import { UI_TEXTS } from '../../shared/ui-texts';
import { AppBar } from './app-bar';
import { DeleteDialog } from './delete-dialog';
import { Pager } from './pager';
import { TaskActionsFacade } from './task-actions.facade';
import { TaskCards } from './task-cards';
import { TaskEditor } from './task-editor';
import { TaskEditorFacade } from './task-editor.facade';
import { TaskFailures } from './task-failures';
import { moveFocus } from './task-focus';
import { TaskListFacade } from './task-list.facade';
import { TaskTable } from './task-table';
import { TaskToolbar } from './task-toolbar';

@Component({
  selector: 'app-task-list-page',
  imports: [
    AppBar,
    DeleteDialog,
    Icon,
    Pager,
    StateBlock,
    TaskCards,
    TaskEditor,
    TaskTable,
    TaskToolbar,
  ],
  providers: [TaskListFacade, TaskFailures, TaskActionsFacade, TaskEditorFacade],
  templateUrl: './task-list.page.html',
  styleUrl: './task-list.page.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TaskListPage {
  protected readonly list = inject(TaskListFacade);
  protected readonly actions = inject(TaskActionsFacade);
  protected readonly editor = inject(TaskEditorFacade);
  protected readonly texts = UI_TEXTS;

  private readonly scroller = viewChild.required<ElementRef<HTMLElement>>('scroller');

  constructor() {
    const host = inject<ElementRef<HTMLElement>>(ElementRef).nativeElement;
    // After the render, when the rows of the reloaded list are there.
    afterRenderEffect(() => {
      const request = this.list.focusRequest();
      if (request) moveFocus(host, request);
    });
    effect(() => {
      this.list.pageIndex();
      this.scroller().nativeElement.scrollTop = 0;
    });
  }
}
