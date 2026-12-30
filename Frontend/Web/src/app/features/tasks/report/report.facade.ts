import { DestroyRef, Injectable, computed, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { Subscription } from 'rxjs';
import { ApiError, firstMessage, toApiError } from '../../../core/api/api-error';
import { ToastService } from '../../../shared/toast/toast.service';
import { UI_TEXTS, format } from '../../../shared/ui-texts';
import { DateField, PeriodEnd, PeriodProblem } from '../period';
import { TaskFilters } from '../task-filters';
import { TaskPriority, TaskStatus } from '../task.model';
import { SortOption } from '../task-query';
import { MACHINE_TIME_ZONE, UTC } from '../task-zone';
import { ReportFile } from './report-file';
import { ReportService, TimeZone } from './report.service';

export type ReportField =
  'search' | 'status' | 'priority' | 'sort' | 'dateField' | 'dateFrom' | 'dateTo' | 'timeZone';
export type ReportFocus = ReportField | 'generate' | 'openPdf';
export type FieldErrors = Readonly<Partial<Record<ReportField, string>>>;

export interface ReportBanner {
  readonly kind: 'warning' | 'error';
  readonly text: string;
  /** The report the browser did not let open by itself. */
  readonly pdfUrl?: string;
}

export interface ZoneOption {
  readonly name: string;
  readonly label: string;
}

/** The parameters of the API (contract 4.8) behind each field, in the order of the screen. */
const FIELD_PARAMETERS: readonly (readonly [ReportField, readonly string[]])[] = [
  ['search', ['search']],
  ['status', ['status']],
  ['priority', ['priority']],
  ['sort', ['sortBy', 'sortDirection']],
  ['dateField', ['dateField']],
  ['dateFrom', ['dateFrom']],
  ['dateTo', ['dateTo']],
  ['timeZone', ['timeZone']],
];

/** Screen logic of the report: its options, the time zones and the generation. */
@Injectable()
export class ReportFacade {
  private readonly service = inject(ReportService);
  private readonly file = inject(ReportFile);
  private readonly toasts = inject(ToastService);
  private readonly destroyRef = inject(DestroyRef);
  private readonly machineZone = inject(MACHINE_TIME_ZONE);
  private request: Subscription | undefined;

  /** The options of the report only; those of the task screen are never changed. */
  readonly filters = inject(TaskFilters);

  private readonly zoneList = signal<readonly TimeZone[] | null>(null);
  private readonly chosenZone = signal<string | null>(null);
  readonly zonesLoading = signal(true);
  readonly generating = signal(false);
  readonly banner = signal<ReportBanner | null>(null);
  readonly fieldErrors = signal<FieldErrors>({});
  /** A new object on each request, so asking twice for the same control focuses it again. */
  readonly focusRequest = signal<{ target: ReportFocus } | null>(null);

  /** What is wrong with the days: found here, or else refused by the API. */
  readonly periodProblem = computed<PeriodProblem | null>(() => {
    const found = this.filters.periodProblem();
    if (found) return found;
    const { dateFrom, dateTo } = this.fieldErrors();
    const messages = [dateFrom, dateTo].filter((message) => message !== undefined);
    return messages.length ? { from: !!dateFrom, to: !!dateTo, messages } : null;
  });

  private readonly isMachineZoneUsable = computed(() => {
    const list = this.zoneList();
    return list ? list.some(({ name }) => name === this.machineZone) : this.machineZone !== '';
  });

  readonly zone = computed(
    () => this.chosenZone() ?? (this.isMachineZoneUsable() ? this.machineZone : UTC),
  );

  readonly zoneNotFound = computed(
    () => !this.zonesLoading() && this.chosenZone() === null && !this.isMachineZoneUsable(),
  );

  readonly zoneOptions = computed<readonly ZoneOption[]>(() => {
    const list = this.zoneList();
    if (list) {
      return list.map(({ name, offset }) => ({
        name,
        label: format(UI_TEXTS['report.zoneOption'], { zone: name, offset }),
      }));
    }
    // Without the list, there are no offsets to show.
    const names = this.zonesLoading() ? [this.zone()] : [this.machineZone || UTC, UTC];
    return [...new Set(names)].map((name) => ({ name, label: name }));
  });

  constructor() {
    this.loadZones();
  }

  /** Copies what the task screen shows, a search still being typed included. */
  start(screen: TaskFilters): void {
    const selection = { ...screen.selection(), search: screen.searchText().trim() };
    this.filters.start(selection, screen.periodOnScreen());
    // The report does not wait: a period on screen is applied, or told to be wrong.
    this.filters.applyPeriodNow();
  }

  setSearch(text: string): void {
    this.filters.typeSearch(text);
    this.clearMessages();
  }

  setStatus(status: TaskStatus | null): void {
    this.filters.setStatus(status);
    this.clearMessages();
  }

  setPriority(priority: TaskPriority | null): void {
    this.filters.setPriority(priority);
    this.clearMessages();
  }

  setSort(sort: SortOption): void {
    this.filters.setSort(sort);
    this.clearMessages();
  }

  setDateField(dateField: DateField): void {
    this.filters.setDateField(dateField);
    this.clearMessages();
  }

  setDay(end: PeriodEnd, day: string | null): void {
    this.filters.typeDay(end, day);
    this.clearMessages();
  }

  clearDay(end: PeriodEnd): void {
    this.filters.clearDay(end);
    this.clearMessages();
  }

  setZone(name: string): void {
    this.chosenZone.set(name);
    this.clearMessages();
  }

  generate(): void {
    if (this.generating()) return;
    this.clearMessages();
    this.filters.applyPeriodNow();
    const problem = this.filters.periodProblem();
    if (problem) {
      this.focus(problem.from ? 'dateFrom' : 'dateTo');
      return;
    }
    this.generating.set(true);
    this.focus('generate');
    const selection = { ...this.filters.selection(), search: this.filters.searchText().trim() };
    this.request = this.service
      .generate(selection, this.zone())
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (bytes) => this.deliver(bytes),
        error: (error: unknown) => this.fail(toApiError(error)),
      });
  }

  cancel(): void {
    if (!this.generating()) return;
    this.request?.unsubscribe();
    this.generating.set(false);
    this.focus('generate');
  }

  private loadZones(): void {
    this.service
      .timeZones()
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (zones) => this.showZones(zones),
        // The screen stays usable with the zones it knows; the next opening asks again.
        error: () => this.zonesLoading.set(false),
      });
  }

  private showZones(zones: readonly TimeZone[]): void {
    const refused = this.zone();
    this.zoneList.set(zones);
    this.zonesLoading.set(false);
    // An error of the zone says nothing about the one now selected.
    if (this.zone() !== refused) {
      this.fieldErrors.update((errors) => ({ ...errors, timeZone: undefined }));
    }
  }

  private deliver(bytes: ArrayBuffer): void {
    this.generating.set(false);
    const pdfUrl = this.file.keep(bytes);
    if (this.file.show(pdfUrl)) {
      this.toasts.success(UI_TEXTS['toast.report']);
      this.focus('generate');
    } else {
      this.banner.set({ kind: 'warning', text: UI_TEXTS['report.blocked'], pdfUrl });
      this.focus('openPdf');
    }
  }

  private fail(error: ApiError): void {
    this.generating.set(false);
    const rejected = toReportErrors(error);
    this.fieldErrors.set(Object.fromEntries(rejected));
    if (rejected.length) {
      this.focus(rejected[0][0]);
      return;
    }
    this.banner.set({ kind: 'error', text: firstMessage(error) });
    this.focus('generate');
  }

  private focus(target: ReportFocus): void {
    this.focusRequest.set({ target });
  }

  private clearMessages(): void {
    this.banner.set(null);
    this.fieldErrors.set({});
  }
}

function toReportErrors({ fieldErrors }: ApiError): [ReportField, string][] {
  return FIELD_PARAMETERS.flatMap(([field, parameters]): [ReportField, string][] => {
    const parameter = parameters.find((name) => fieldErrors[name]);
    return parameter ? [[field, fieldErrors[parameter]]] : [];
  });
}
