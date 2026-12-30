import { Injectable, computed, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { Subject, debounceTime, of, switchMap, timer } from 'rxjs';
import { DayEntry } from '../../shared/date-field/date-field';
import { UI_TEXTS, format } from '../../shared/ui-texts';
import {
  DateField,
  NO_PERIOD,
  Period,
  PeriodEnd,
  hasDays,
  isCompleteDay,
  periodProblem,
  samePeriod,
} from './period';
import { TaskPriority, TaskStatus } from './task.model';
import { TaskZone } from './task-zone';
import { INITIAL_SELECTION, Selection, SortOption, isFiltered } from './task-query';

export const SEARCH_DELAY_MS = 400;

export interface AppliedSelection {
  /** The button that applied it goes away with it. */
  readonly keepFocus: boolean;
}

/** Search, filters, period and sort, shared by the list and the board. */
@Injectable()
export class TaskFilters {
  private readonly typing = new Subject<void>();
  private readonly changes = new Subject<AppliedSelection>();
  private readonly current = signal<Selection>(INITIAL_SELECTION);
  private readonly periodChanges = new Subject<number>();
  private readonly zone = inject(TaskZone);
  private readonly chosenDateField = signal<DateField>(NO_PERIOD.dateField);
  private readonly days = {
    from: signal<DayEntry>({ day: '' }),
    to: signal<DayEntry>({ day: '' }),
  };
  /** A problem is told only once the wait ends. */
  private readonly problemTold = signal(false);

  readonly applied = this.changes.asObservable();
  readonly selection = this.current.asReadonly();
  readonly searchText = signal('');
  /** The period as on screen; the one applied is in the selection. */
  readonly dateField = this.chosenDateField.asReadonly();
  readonly from = this.days.from.asReadonly();
  readonly to = this.days.to.asReadonly();
  private readonly problem = computed(() => periodProblem(this.from().day, this.to().day));
  readonly periodProblem = computed(() => (this.problemTold() ? this.problem() : null));
  readonly showsUtcNote = computed(() => this.zone.isFallback() && hasDays(this.current().period));
  readonly hasFilters = computed(
    () =>
      this.searchText() !== '' ||
      isFiltered(this.current()) ||
      this.from().day !== '' ||
      this.to().day !== '',
  );
  readonly filtersLabel = computed(() => {
    const { status, priority, period } = this.current();
    const chosen = [status !== null, priority !== null, hasDays(period)];
    const count = chosen.filter(Boolean).length;
    return count ? format(UI_TEXTS['list.filtersActive'], { count }) : UI_TEXTS['list.filters'];
  });

  constructor() {
    this.typing.pipe(debounceTime(SEARCH_DELAY_MS), takeUntilDestroyed()).subscribe(() => {
      const search = this.searchText().trim();
      if (search !== this.current().search) this.apply({ search });
    });
    // A newer change takes the place of one still waiting.
    this.periodChanges
      .pipe(
        switchMap((delay) => (delay ? timer(delay) : of(0))),
        takeUntilDestroyed(),
      )
      .subscribe(() => this.settlePeriod());
  }

  /** Begins with what was taken from elsewhere; nothing is applied. */
  start(selection: Selection, periodOnScreen: Period = selection.period): void {
    this.current.set(selection);
    this.searchText.set(selection.search);
    this.showPeriod(periodOnScreen);
  }

  /** The period as on screen, applied or not; a half typed day goes as empty. */
  periodOnScreen(): Period {
    const whole = ({ day }: DayEntry) => (isCompleteDay(day) ? day : '');
    return { dateField: this.dateField(), from: whole(this.from()), to: whole(this.to()) };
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

  setDateField(dateField: DateField): void {
    this.chosenDateField.set(dateField);
    this.applyPeriodNow();
  }

  typeDay(end: PeriodEnd, day: string | null): void {
    this.days[end].set({ day });
    if (!this.problem()) this.problemTold.set(false);
    this.periodChanges.next(SEARCH_DELAY_MS);
  }

  clearDay(end: PeriodEnd): void {
    this.days[end].set({ day: '' });
    this.applyPeriodNow();
  }

  applyPeriodNow(): void {
    this.periodChanges.next(0);
  }

  /** Enter in a date field. As in Search, it asks even with nothing new: that retries a failure. */
  enterPeriod(): void {
    const before = this.current();
    this.applyPeriodNow();
    if (this.current() === before && this.validPeriod()) this.apply({});
  }

  clearFilters(): void {
    this.searchText.set('');
    this.showPeriod(NO_PERIOD);
    this.apply({ search: '', status: null, priority: null, period: NO_PERIOD }, true);
  }

  /** The board has no status filter. Nothing is applied: a view that opens loads anyway. */
  dropStatus(): void {
    this.current.update((selection) => ({ ...selection, status: null }));
  }

  private showPeriod({ dateField, from, to }: Period): void {
    this.chosenDateField.set(dateField);
    this.days.from.set({ day: from });
    this.days.to.set({ day: to });
    this.problemTold.set(false);
  }

  /** A period that is wrong or unfinished leaves the last valid one applied. */
  private settlePeriod(): void {
    this.problemTold.set(this.problem() !== null);
    const period = this.validPeriod();
    if (period && !samePeriod(period, this.current().period)) this.apply({ period });
  }

  /** The period on screen, when it can be sent. */
  private validPeriod(): Period | null {
    const from = this.from().day;
    const to = this.to().day;
    if (this.problem() || !isCompleteDay(from) || !isCompleteDay(to)) return null;
    return { dateField: this.dateField(), from, to };
  }

  private apply(changes: Partial<Selection>, keepFocus = false): void {
    this.current.update((selection) => ({ ...selection, ...changes }));
    this.changes.next({ keepFocus });
  }
}
