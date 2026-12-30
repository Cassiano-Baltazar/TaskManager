import { DestroyRef, computed, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { EMPTY, Observable, Subject, catchError, map, switchMap } from 'rxjs';
import { firstMessage, toApiError } from '../../../core/api/api-error';
import { UI_TEXTS } from '../../../shared/ui-texts';
import { Task, TaskPage, TaskStatus } from '../task.model';
import { ShownMove } from '../task-actions.facade';
import { MAX_PAGE_SIZE, PAGE_SIZE, Selection, isFiltered, onlyDoneHasDates } from '../task-query';
import { TaskService } from '../task.service';

export type ColumnView = 'loading' | 'failed' | 'empty' | 'tasks';

/** A reload keeps what was loaded; a restart goes back to the first page; more adds the next one. */
export type ColumnCall = 'reload' | 'restart' | 'more';

export interface ColumnEvents {
  /** A call failed while there are cards to keep. */
  readonly failed: (message: string) => void;
  readonly settled: (call: ColumnCall) => void;
}

interface Request {
  readonly call: ColumnCall;
  readonly selection: Selection;
  readonly pageIndex: number;
  readonly pageSize: number;
}

interface Cards {
  readonly tasks: readonly Task[];
  readonly total: number;
}

/** The server data: a move still to be shown by it is kept apart, in Move. */
interface Content extends Cards {
  /** How many pages of PAGE_SIZE are loaded. */
  readonly pages: number;
  readonly selection: Selection;
}

/**
 * A move shown before the server data has it: the task as it arrives here, or null where it leaves.
 * Once the API confirms it, the next reload of the column replaces it.
 */
interface Move {
  readonly task: Task | null;
  readonly confirmed: boolean;
}

/** The tasks of one status on the board: its own calls, so it loads and fails on its own. */
export class BoardColumn {
  private readonly requests = new Subject<Request>();
  private readonly content = signal<Content | null>(null);
  private readonly moves = signal<ReadonlyMap<number, Move>>(new Map());
  private acceptedReloads = 0;
  private readonly cards = computed(() => {
    const content = this.content();
    return content && withMoves(content, this.moves());
  });

  readonly loading = signal(false);
  readonly loadingMore = signal(false);
  readonly failure = signal<string | null>(null);
  /** Changes each time the column has to be scrolled to the top. */
  readonly scrollResets = signal(0);

  readonly tasks = computed(() => this.cards()?.tasks ?? []);
  readonly total = computed(() => this.cards()?.total ?? null);
  readonly hasMore = computed(() => {
    const content = this.content();
    return content !== null && content.tasks.length < content.total;
  });
  readonly emptyText = computed(() => {
    const selection = this.content()?.selection;
    if (!selection) return UI_TEXTS['board.emptyColumn'];
    if (this.status !== TaskStatus.Done && onlyDoneHasDates(selection)) {
      return UI_TEXTS['period.onlyDone'];
    }
    const filtered = isFiltered({ ...selection, status: null });
    return UI_TEXTS[filtered ? 'noResults.title' : 'board.emptyColumn'];
  });
  readonly view = computed<ColumnView>(() => {
    if (!this.content()) return this.failure() ? 'failed' : 'loading';
    return this.tasks().length ? 'tasks' : 'empty';
  });

  constructor(
    readonly status: TaskStatus,
    private readonly service: TaskService,
    private readonly events: ColumnEvents,
    destroyRef: DestroyRef,
  ) {
    // switchMap drops the older call, so a late answer never overwrites a newer one.
    this.requests
      .pipe(
        switchMap((request) => this.fetch(request)),
        takeUntilDestroyed(destroyRef),
      )
      .subscribe(([request, page]) => this.accept(request, page));
  }

  restart(selection: Selection): void {
    this.load('restart', selection, 1);
  }

  reload(selection: Selection): void {
    const loaded = this.content()?.pages ?? 1;
    this.load('reload', selection, Math.min(loaded, MAX_PAGE_SIZE / PAGE_SIZE));
  }

  loadMore(): void {
    const content = this.content();
    if (!content || this.loading() || this.loadingMore()) return;
    const { selection, pages } = content;
    // A confirmed move not reloaded yet shifts the server pages by one: the next would skip a task.
    if ([...this.moves().values()].some((move) => move.confirmed)) {
      this.reload(selection);
      return;
    }
    this.loadingMore.set(true);
    this.requests.next({ call: 'more', selection, pageIndex: pages + 1, pageSize: PAGE_SIZE });
  }

  /** Shows a task arriving on top (task) or leaving (null) until the server data has it. */
  move(id: number, task: Task | null): ShownMove {
    const previous = this.moves().get(id);
    const move: Move = { task, confirmed: false };
    const reloadsBefore = this.acceptedReloads;
    this.setMove(id, move);
    if (task) this.scrollToTop();
    const replace = (next?: Move) => {
      if (this.moves().get(id) === move) this.setMove(id, next);
    };
    return {
      confirm: () => replace({ task, confirmed: true }),
      // What a newer reload brought is not covered again with the move from before it.
      undo: () => replace(this.acceptedReloads === reloadsBefore ? previous : undefined),
    };
  }

  private setMove(id: number, move?: Move): void {
    const moves = new Map(this.moves());
    moves.delete(id);
    if (move) moves.set(id, move);
    this.moves.set(moves);
  }

  private forgetConfirmedMoves(): void {
    const pending = [...this.moves()].filter(([, move]) => !move.confirmed);
    this.moves.set(new Map(pending));
  }

  private load(call: ColumnCall, selection: Selection, pages: number): void {
    this.loading.set(true);
    this.loadingMore.set(false);
    this.failure.set(null);
    this.requests.next({ call, selection, pageIndex: 1, pageSize: pages * PAGE_SIZE });
  }

  private fetch(request: Request): Observable<readonly [Request, TaskPage]> {
    const { selection, pageIndex, pageSize } = request;
    const query = { ...selection, status: this.status, pageIndex };
    return this.service.list(query, pageSize).pipe(
      map((page) => [request, page] as const),
      catchError((error: unknown) => {
        this.fail(request, firstMessage(toApiError(error)));
        return EMPTY;
      }),
    );
  }

  private accept(request: Request, { data, totalResults }: TaskPage): void {
    const { call, selection, pageSize } = request;
    if (call === 'more') {
      this.append(data, totalResults);
    } else {
      this.content.set({
        tasks: data,
        total: totalResults,
        pages: pageSize / PAGE_SIZE,
        selection,
      });
      this.acceptedReloads++;
      this.forgetConfirmedMoves();
      if (call === 'restart') this.scrollToTop();
    }
    this.settle(call);
  }

  private append(data: readonly Task[], total: number): void {
    const content = this.content()!;
    const shown = new Set(content.tasks.map((task) => task.id));
    const added = data.filter((task) => !shown.has(task.id));
    const tasks = [...content.tasks, ...added];
    this.content.set({ ...content, tasks, total, pages: content.pages + 1 });
    // Nothing new: what is missing was added above, and only a reload brings it.
    if (!added.length && tasks.length < total) this.reload(content.selection);
  }

  private fail({ call }: Request, message: string): void {
    if (this.content()) this.events.failed(message);
    else this.failure.set(message);
    this.settle(call);
  }

  private settle(call: ColumnCall): void {
    if (call === 'more') this.loadingMore.set(false);
    else this.loading.set(false);
    this.events.settled(call);
  }

  private scrollToTop(): void {
    this.scrollResets.update((count) => count + 1);
  }
}

function withMoves(cards: Cards, moves: ReadonlyMap<number, Move>): Cards {
  let { tasks, total } = cards;
  for (const [id, { task }] of moves) {
    const others = tasks.filter((shown) => shown.id !== id);
    // Counted only if the server data does not show the move yet.
    total += Number(task !== null) - (tasks.length - others.length);
    tasks = task ? [task, ...others] : others;
  }
  return { tasks, total };
}
