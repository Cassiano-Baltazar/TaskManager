import { DragDropRegistry } from '@angular/cdk/drag-drop';
import {
  ChangeDetectionStrategy,
  Component,
  DOCUMENT,
  DestroyRef,
  computed,
  effect,
  inject,
  untracked,
} from '@angular/core';
import { injectDesktop } from '../../../shared/breakpoint';
import { UI_TEXTS, format } from '../../../shared/ui-texts';
import { CurrentTaskView } from '../current-task-view';
import { STATUS_LOOK } from '../task.model';
import { BoardColumnView } from './board-column-view';
import { TaskBoardFacade } from './task-board.facade';

const DRAGGING_CLASS = 'board-dragging';
const REFUSED_CLASS = 'board-refused';

/** The board: the three columns, the tabs of the phone and the end of a drag that is not a drop. */
@Component({
  selector: 'app-board-view',
  imports: [BoardColumnView],
  providers: [TaskBoardFacade],
  templateUrl: './board-view.html',
  styleUrl: './board-view.scss',
  host: {
    '(document:keydown.escape)': 'cancelDrag()',
    '(window:blur)': 'cancelDrag()',
  },
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class BoardView {
  protected readonly board = inject(TaskBoardFacade);
  protected readonly texts = UI_TEXTS;
  private readonly registry = inject(DragDropRegistry);

  protected readonly tabs = computed(() =>
    this.board.columns.map((column) => {
      const name = STATUS_LOOK[column.status].label;
      const count = column.total();
      const label = count === null ? name : format(UI_TEXTS['board.tab'], { status: name, count });
      return { status: column.status, label };
    }),
  );

  constructor() {
    const destroyRef = inject(DestroyRef);
    inject(CurrentTaskView).show(this.board, destroyRef);
    this.showCursor(destroyRef);
    const isDesktop = injectDesktop();
    effect(() => {
      if (!isDesktop()) untracked(() => this.cancelDrag());
    });
  }

  /**
   * CDK has no way to cancel: the drag is forgotten, then ended as if the button were released.
   * DragDropRegistry.pointerUp is marked @docs-private: check this on every CDK upgrade.
   */
  protected cancelDrag(): void {
    if (this.board.cancelDrag()) this.registry.pointerUp.next(new MouseEvent('mouseup'));
  }

  /** On the body, because the pointer can be anywhere in the window. */
  private showCursor(destroyRef: DestroyRef): void {
    const { classList } = inject(DOCUMENT).body;
    effect(() => {
      const hovered = this.board.hovered();
      classList.toggle(DRAGGING_CLASS, this.board.dragged() !== null);
      classList.toggle(
        REFUSED_CLASS,
        hovered !== null && this.board.dropTarget(hovered) === 'refused',
      );
    });
    destroyRef.onDestroy(() => classList.remove(DRAGGING_CLASS, REFUSED_CLASS));
  }
}
