import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  Injector,
  afterNextRender,
  afterRenderEffect,
  effect,
  inject,
  signal,
  viewChild,
} from '@angular/core';
import { RouterOutlet } from '@angular/router';
import { Icon } from '../../shared/icon/icon';
import { UI_TEXTS } from '../../shared/ui-texts';
import { AppBar } from './app-bar';
import { BoardView } from './board/board-view';
import { CurrentTaskView } from './current-task-view';
import { DeleteDialog } from './delete-dialog';
import { ReportFile } from './report/report-file';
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
  imports: [
    AppBar,
    BoardView,
    DeleteDialog,
    Icon,
    RouterOutlet,
    TaskEditor,
    TaskListView,
    TaskToolbar,
  ],
  providers: [
    TaskFilters,
    ViewMode,
    CurrentTaskView,
    { provide: TaskView, useExisting: CurrentTaskView },
    TaskFailures,
    TaskActionsFacade,
    TaskEditorFacade,
    ReportFile,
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

  /** The report screen is over this one, which cannot be reached meanwhile. */
  protected readonly covered = signal(false);

  private readonly scroller = viewChild.required<ElementRef<HTMLElement>>('scroller');
  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef).nativeElement;
  private readonly injector = inject(Injector);

  constructor() {
    const view = inject(CurrentTaskView);
    // After the render, when the rows or cards of the reloaded view are there.
    afterRenderEffect(() => {
      const request = view.focusRequest();
      if (request) moveFocus(this.host, request, view.keptControl);
    });
    effect(() => {
      this.viewMode.view();
      this.scroller().nativeElement.scrollTop = 0;
    });
  }

  protected reportClosed(): void {
    this.covered.set(false);
    afterNextRender(() => this.focusReportButton(), { injector: this.injector });
  }

  /** Without scrolling: the screen stays as it was left. */
  private focusReportButton(): void {
    const buttons = Array.from(this.host.querySelectorAll<HTMLElement>('[data-report]'));
    buttons.find((button) => button.getClientRects().length > 0)?.focus({ preventScroll: true });
  }
}
