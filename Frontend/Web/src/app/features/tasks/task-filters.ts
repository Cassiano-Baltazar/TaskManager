import { Injectable, computed, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { Subject, debounceTime } from 'rxjs';
import { UI_TEXTS, format } from '../../shared/ui-texts';
import { TaskPriority, TaskStatus } from './task.model';
import { INITIAL_SELECTION, Selection, SortOption, isFiltered } from './task-query';

export const SEARCH_DELAY_MS = 400;

export interface AppliedSelection {
  /** The button that applied it goes away with it. */
  readonly keepFocus: boolean;
}

/** Search, filters and sort, shared by the list and the board. */
@Injectable()
export class TaskFilters {
  private readonly typing = new Subject<void>();
  private readonly changes = new Subject<AppliedSelection>();
  private readonly current = signal<Selection>(INITIAL_SELECTION);

  readonly applied = this.changes.asObservable();
  readonly selection = this.current.asReadonly();
  readonly searchText = signal('');
  readonly hasFilters = computed(() => this.searchText() !== '' || isFiltered(this.current()));
  readonly filtersLabel = computed(() => {
    const { status, priority } = this.current();
    const count = [status, priority].filter((value) => value !== null).length;
    return count ? format(UI_TEXTS['list.filtersActive'], { count }) : UI_TEXTS['list.filters'];
  });

  constructor() {
    this.typing.pipe(debounceTime(SEARCH_DELAY_MS), takeUntilDestroyed()).subscribe(() => {
      const search = this.searchText().trim();
      if (search !== this.current().search) this.apply({ search });
    });
  }

  /** Begins with a selection taken from elsewhere; nothing is applied. */
  start(selection: Selection): void {
    this.current.set(selection);
    this.searchText.set(selection.search);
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
    this.apply({ search: '', status: null, priority: null }, true);
  }

  /** The board has no status filter. Nothing is applied: a view that opens loads anyway. */
  dropStatus(): void {
    this.current.update((selection) => ({ ...selection, status: null }));
  }

  private apply(changes: Partial<Selection>, keepFocus = false): void {
    this.current.update((selection) => ({ ...selection, ...changes }));
    this.changes.next({ keepFocus });
  }
}
