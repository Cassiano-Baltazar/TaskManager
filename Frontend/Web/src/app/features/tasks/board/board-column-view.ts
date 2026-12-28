import { CdkDrag, CdkDragEnd, CdkDragMove, CdkDropList } from '@angular/cdk/drag-drop';
import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  computed,
  effect,
  inject,
  input,
  viewChild,
} from '@angular/core';
import { injectDesktop } from '../../../shared/breakpoint';
import { StateBlock } from '../../../shared/state-block/state-block';
import { UI_TEXTS, format } from '../../../shared/ui-texts';
import { StatusChip } from '../chips';
import { STATUS_LOOK, Task } from '../task.model';
import { controlOf } from '../task-focus';
import { countText } from '../task-view';
import { BoardCard } from './board-card';
import { BoardColumn } from './board-column';
import { statusAt } from './drop-point';
import { TaskBoardFacade } from './task-board.facade';

/** On a touch screen a swipe over a card has to keep scrolling. */
const DRAG_START_DELAY = { touch: 300, mouse: 0 };

/** One column of the board: header, cards and Load more. On the phone it is shown without header. */
@Component({
  selector: 'app-board-column',
  host: {
    '[attr.data-column]': 'column().status',
    '[class.column--selected]': 'board.tab() === column().status',
    '[class.column--allowed]': 'target() === "allowed"',
    '[class.column--over]': 'isOver()',
  },
  imports: [BoardCard, CdkDrag, CdkDropList, StateBlock, StatusChip],
  templateUrl: './board-column-view.html',
  styleUrl: './board-column-view.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class BoardColumnView {
  readonly column = input.required<BoardColumn>();
  protected readonly board = inject(TaskBoardFacade);
  protected readonly texts = UI_TEXTS;
  protected readonly dragStartDelay = DRAG_START_DELAY;
  protected readonly isDesktop = injectDesktop();

  protected readonly tasks = computed(() => this.board.tasksOf(this.column().status));
  protected readonly target = computed(() => this.board.dropTarget(this.column().status));
  protected readonly isOver = computed(
    () => this.target() === 'allowed' && this.board.hovered() === this.column().status,
  );
  protected readonly headingId = computed(() => `board-column-${this.column().status}`);
  protected readonly label = computed(() => {
    const { status, total } = this.column();
    const name = STATUS_LOOK[status].label;
    const count = countText(total());
    return count ? format(UI_TEXTS['board.columnLabel'], { status: name, count }) : name;
  });

  /** What had the focus in the card pressed: the drag takes the card out of the page. */
  private focused: HTMLElement | null = null;
  private readonly body = viewChild.required<ElementRef<HTMLElement>>('body');

  constructor() {
    effect(() => {
      this.column().scrollResets();
      this.body().nativeElement.scrollTop = 0;
    });
  }

  protected canDrag(task: Task): boolean {
    return this.isDesktop() && this.board.canDrag(task);
  }

  protected press(card: EventTarget | null): void {
    const active = document.activeElement as HTMLElement | null;
    this.focused = (card as HTMLElement).contains(active) ? active : null;
  }

  protected dragOver({ pointerPosition }: CdkDragMove): void {
    this.board.dragOver(statusAt(pointerPosition));
  }

  protected drop({ dropPoint, event }: CdkDragEnd): void {
    // The system took the touch over: that is not a drop.
    const target = event.type === 'touchcancel' ? null : statusAt(dropPoint);
    const moved = this.board.endDrag(target, this.focused && controlOf(this.focused));
    // A card that did not move is back in its place, with the element that had the focus.
    if (!moved && document.activeElement === document.body) this.focused?.focus();
  }
}
