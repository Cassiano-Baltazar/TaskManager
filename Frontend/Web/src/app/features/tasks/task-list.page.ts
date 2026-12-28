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
import { UI_TEXTS } from '../../shared/ui-texts';
import { AppBar } from './app-bar';
import { BoardView } from './board/board-view';
import { CurrentTaskView } from './current-task-view';
import { DeleteDialog } from './delete-dialog';
import { TaskActionsFacade } from './task-actions.facade';
import { TaskEditor } from './task-editor';
import { TaskEditorFacade } from './task-editor.facade';
import { TaskFailures } from './task-failures';
import { TaskFilters } from './task-filters';
import { moveFocus } from './task-focus';
import { TaskListView } from './task-list-view';
import { TaskToolbar } from './task-toolbar';
import { TaskView } from './task-view';
import { ViewMode } from './view-mode';

/** The task screen: what the list and the board share, and the one of them that is chosen. */
@Component({
  selector: 'app-task-list-page',
  imports: [AppBar, BoardView, DeleteDialog, Icon, TaskEditor, TaskListView, TaskToolbar],
  providers: [
    TaskFilters,
    ViewMode,
    CurrentTaskView,
    { provide: TaskView, useExisting: CurrentTaskView },
    TaskFailures,
    TaskActionsFacade,
    TaskEditorFacade,
  ],
  templateUrl: './task-list.page.html',
  styleUrl: './task-list.page.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TaskListPage {
  protected readonly actions = inject(TaskActionsFacade);
  protected readonly editor = inject(TaskEditorFacade);
  protected readonly viewMode = inject(ViewMode);
  protected readonly texts = UI_TEXTS;

  private readonly scroller = viewChild.required<ElementRef<HTMLElement>>('scroller');

  constructor() {
    const view = inject(CurrentTaskView);
    const host = inject<ElementRef<HTMLElement>>(ElementRef).nativeElement;
    // After the render, when the rows or cards of the reloaded view are there.
    afterRenderEffect(() => {
      const request = view.focusRequest();
      if (request) moveFocus(host, request, view.keptControl);
    });
    effect(() => {
      this.viewMode.view();
      this.scroller().nativeElement.scrollTop = 0;
    });
  }
}
