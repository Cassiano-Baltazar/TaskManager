import { Injectable, computed, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { EMPTY, Subject, catchError, debounceTime, map, switchMap } from 'rxjs';
import { firstMessage, toApiError } from '../../core/api/api-error';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS, format } from '../../shared/ui-texts';
import { TaskPage, TaskPriority, TaskStatus } from './task.model';
import { INITIAL_QUERY, SortOption, TaskQuery } from './task-query';
import { TaskService } from './task.service';

export type ListView = 'loading' | 'failed' | 'empty' | 'noMatch' | 'list';

interface LoadedPage {
  readonly page: TaskPage;
  readonly query: TaskQuery;
}

/** Where the keyboard focus belongs once the list shows a change. */
export interface FocusRequest {
  readonly taskId: number | null;
  /** The status action of the task, New task, or wherever the focus already is. */
  readonly focus: 'status' | 'newTask' | 'keep';
}

export interface TaskChange extends FocusRequest {
  /** Keeps the actions of the task disabled until the list is up to date. */
  readonly lock: boolean;
}

/** For a button that may disappear with its own click. */
const KEEP_FOCUS: FocusRequest = { taskId: null, focus: 'keep' };

export const SEARCH_DELAY_MS = 400;

/** Screen logic of the task list: query, loading and paging. */
@Injectable()
export class TaskListFacade {
  private readonly service = inject(TaskService);
  private readonly toasts = inject(ToastService);
  private readonly requests = new Subject<void>();
  private readonly typing = new Subject<void>();
  private readonly outdated = signal<ReadonlySet<number>>(new Set());
  private awaitedFocus: FocusRequest | null = null;
  /** Set when a reload that can lose the focus ends; a new object each time, so that it always acts. */
  readonly focusRequest = signal<FocusRequest | null>(null);

  private readonly loaded = signal<LoadedPage | null>(null);
  readonly query = signal<TaskQuery>(INITIAL_QUERY);
  readonly searchText = signal('');
  readonly loading = signal(false);
  readonly failure = signal<string | null>(null);

  readonly tasks = computed(() => this.loaded()?.page.data ?? []);
  readonly pageIndex = computed(() => this.loaded()?.page.pageIndex ?? 1);
  readonly totalPages = computed(() => this.loaded()?.page.totalPages ?? 0);

  readonly view = computed<ListView>(() => {
    const loaded = this.loaded();
    if (!loaded) return this.failure() ? 'failed' : 'loading';
    if (loaded.page.totalResults > 0) return 'list';
    return isFiltered(loaded.query) ? 'noMatch' : 'empty';
  });

  readonly countText = computed(() => {
    const total = this.loaded()?.page.totalResults;
    if (total === undefined) return '';
    return total === 1
      ? UI_TEXTS['list.countOne']
      : format(UI_TEXTS['list.count'], { count: total });
  });

  readonly positionText = computed(() =>
    format(UI_TEXTS['paging.position'], { page: this.pageIndex(), total: this.totalPages() }),
  );

  readonly hasFilters = computed(() => this.searchText() !== '' || isFiltered(this.query()));

  readonly filtersLabel = computed(() => {
    const { status, priority } = this.query();
    const count = [status, priority].filter((value) => value !== null).length;
    return count ? format(UI_TEXTS['list.filtersActive'], { count }) : UI_TEXTS['list.filters'];
  });

  constructor() {
    this.listenToRequests();
    this.listenToSearches();
    this.reload();
  }

  reload(): void {
    this.requests.next();
  }

  retry(): void {
    this.awaitedFocus = KEEP_FOCUS;
    this.reload();
  }

  isOutdated(taskId: number): boolean {
    return this.outdated().has(taskId);
  }

  reloadAfterChange({ taskId, focus, lock }: TaskChange): void {
    if (lock && taskId !== null) this.outdated.update((ids) => new Set(ids).add(taskId));
    this.awaitedFocus = { taskId, focus };
    this.reload();
  }

  typeSearch(text: string): void {
    this.searchText.set(text);
    this.typing.next();
  }

  searchNow(): void {
    this.apply({ search: this.searchText().trim() });
  }

  setStatus(status: TaskStatus | null): void {
    this.apply({ status });
  }

  setPriority(priority: TaskPriority | null): void {
    this.apply({ priority });
  }

  setSort(sort: SortOption): void {
    this.apply({ sort });
  }

  clearFilters(): void {
    this.searchText.set('');
    this.awaitedFocus = KEEP_FOCUS;
    this.apply({ search: '', status: null, priority: null });
  }

  previousPage(): void {
    this.goToPage(this.pageIndex() - 1);
  }

  nextPage(): void {
    this.goToPage(this.pageIndex() + 1);
  }

  private goToPage(pageIndex: number): void {
    if (this.loading() || pageIndex < 1 || pageIndex > this.totalPages()) return;
    this.query.update((query) => ({ ...query, pageIndex }));
    this.awaitedFocus = KEEP_FOCUS;
    this.reload();
  }

  private apply(changes: Partial<TaskQuery>): void {
    this.query.update((query) => ({ ...query, ...changes, pageIndex: 1 }));
    this.reload();
  }

  private listenToSearches(): void {
    this.typing.pipe(debounceTime(SEARCH_DELAY_MS), takeUntilDestroyed()).subscribe(() => {
      const search = this.searchText().trim();
      if (search !== this.query().search) this.apply({ search });
    });
  }

  /** switchMap drops the older request, so a late answer never overwrites a newer one. */
  private listenToRequests(): void {
    this.requests
      .pipe(
        switchMap(() => this.fetch(this.query())),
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
    if (!isSameSelection(loaded.query, failed)) return;
    this.query.update((query) => ({ ...query, pageIndex: loaded.page.pageIndex }));
  }

  private settle(): void {
    this.loading.set(false);
    this.outdated.set(new Set());
    if (this.awaitedFocus) this.focusRequest.set({ ...this.awaitedFocus });
    this.awaitedFocus = null;
  }

  private accept(loaded: LoadedPage): void {
    const { data, totalPages } = loaded.page;
    const lastPage = Math.max(totalPages, 1);
    if (data.length === 0 && lastPage < this.query().pageIndex) {
      this.query.update((query) => ({ ...query, pageIndex: lastPage }));
      this.reload();
      return;
    }
    this.loaded.set(loaded);
    this.settle();
  }
}

function isSameSelection(first: TaskQuery, second: TaskQuery): boolean {
  return (
    first.search === second.search &&
    first.status === second.status &&
    first.priority === second.priority &&
    first.sort === second.sort
  );
}

function isFiltered({ search, status, priority }: TaskQuery): boolean {
  return search !== '' || status !== null || priority !== null;
}
