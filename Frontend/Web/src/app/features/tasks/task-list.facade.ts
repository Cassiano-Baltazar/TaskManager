import { Injectable, computed, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { EMPTY, Subject, catchError, map, switchMap } from 'rxjs';
import { firstMessage, toApiError } from '../../core/api/api-error';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS, format } from '../../shared/ui-texts';
import { samePeriod } from './period';
import { TaskPage, TaskStatus } from './task.model';
import { TaskFilters } from './task-filters';
import { Selection, TaskQuery, isFiltered, onlyDoneHasDates } from './task-query';
import {
  KEEP_FOCUS,
  CardControl,
  PendingReload,
  TaskChange,
  TaskView,
  countText,
} from './task-view';
import { TaskService } from './task.service';

export type ListView = 'loading' | 'failed' | 'empty' | 'noMatch' | 'list';

interface LoadedPage {
  readonly page: TaskPage;
  readonly query: TaskQuery;
}

/** Screen logic of the task list: loading and paging. */
@Injectable()
export class TaskListFacade implements TaskView {
  private readonly service = inject(TaskService);
  private readonly toasts = inject(ToastService);
  private readonly filters = inject(TaskFilters);
  private readonly requests = new Subject<void>();
  private readonly pending = new PendingReload();
  private requestedPage = 1;

  private readonly loaded = signal<LoadedPage | null>(null);
  readonly loading = signal(false);
  readonly failure = signal<string | null>(null);
  readonly focusRequest = this.pending.focusRequest;
  readonly keptControl: CardControl = 'statusAction';

  readonly tasks = computed(() => this.loaded()?.page.data ?? []);
  readonly pageIndex = computed(() => this.loaded()?.page.pageIndex ?? 1);
  readonly totalPages = computed(() => this.loaded()?.page.totalPages ?? 0);

  readonly view = computed<ListView>(() => {
    const loaded = this.loaded();
    if (!loaded) return this.failure() ? 'failed' : 'loading';
    if (loaded.page.totalResults > 0) return 'list';
    return isFiltered(loaded.query) ? 'noMatch' : 'empty';
  });

  readonly noMatchMessage = computed(() => {
    const query = this.loaded()?.query;
    const otherStatus = query && query.status !== null && query.status !== TaskStatus.Done;
    return UI_TEXTS[
      otherStatus && onlyDoneHasDates(query) ? 'period.onlyDone' : 'noResults.message'
    ];
  });

  readonly countText = computed(() => countText(this.loaded()?.page.totalResults ?? null));

  readonly positionText = computed(() =>
    format(UI_TEXTS['paging.position'], { page: this.pageIndex(), total: this.totalPages() }),
  );

  constructor() {
    this.listenToRequests();
    this.filters.applied.pipe(takeUntilDestroyed()).subscribe(({ keepFocus }) => {
      if (keepFocus) this.pending.awaitFocus(KEEP_FOCUS);
      this.requestedPage = 1;
      this.reload();
    });
    this.reload();
  }

  reload(): void {
    this.requests.next();
  }

  retry(): void {
    this.pending.awaitFocus(KEEP_FOCUS);
    this.reload();
  }

  isOutdated(taskId: number): boolean {
    return this.pending.isOutdated(taskId);
  }

  reloadAfterChange(change: TaskChange): void {
    this.pending.await(change);
    this.reload();
  }

  previousPage(): void {
    this.goToPage(this.pageIndex() - 1);
  }

  nextPage(): void {
    this.goToPage(this.pageIndex() + 1);
  }

  private goToPage(pageIndex: number): void {
    if (this.loading() || pageIndex < 1 || pageIndex > this.totalPages()) return;
    this.requestedPage = pageIndex;
    this.pending.awaitFocus(KEEP_FOCUS);
    this.reload();
  }

  /** switchMap drops the older request, so a late answer never overwrites a newer one. */
  private listenToRequests(): void {
    this.requests
      .pipe(
        switchMap(() => this.fetch({ ...this.filters.selection(), pageIndex: this.requestedPage })),
        takeUntilDestroyed(),
      )
      .subscribe((loaded) => this.accept(loaded));
  }

  private fetch(query: TaskQuery) {
    this.loading.set(true);
    this.failure.set(null);
    return this.service.list(query).pipe(
      map((page): LoadedPage => ({ page, query })),
      catchError((error: unknown) => {
        this.showFailure(firstMessage(toApiError(error)), query);
        return EMPTY;
      }),
    );
  }

  private showFailure(message: string, failed: TaskQuery): void {
    const loaded = this.loaded();
    if (loaded) {
      this.toasts.error(message);
      this.stayOnLoadedPage(loaded, failed);
    } else {
      this.failure.set(message);
    }
    this.settle();
  }

  /** After a failed page change, the next reload asks for the page on screen. */
  private stayOnLoadedPage(loaded: LoadedPage, failed: TaskQuery): void {
    if (isSameSelection(loaded.query, failed)) this.requestedPage = loaded.page.pageIndex;
  }

  private settle(): void {
    this.loading.set(false);
    this.pending.settle();
  }

  private accept(loaded: LoadedPage): void {
    const { data, totalPages } = loaded.page;
    const lastPage = Math.max(totalPages, 1);
    if (data.length === 0 && lastPage < this.requestedPage) {
      this.requestedPage = lastPage;
      this.reload();
      return;
    }
    this.loaded.set(loaded);
    this.settle();
  }
}

function isSameSelection(first: Selection, second: Selection): boolean {
  return (
    first.search === second.search &&
    first.status === second.status &&
    first.priority === second.priority &&
    first.sort === second.sort &&
    samePeriod(first.period, second.period)
  );
}
