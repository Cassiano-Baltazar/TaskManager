import { Location } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  afterNextRender,
  afterRenderEffect,
  inject,
  viewChild,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Banner } from '../../../shared/banner/banner';
import { isDesktop } from '../../../shared/breakpoint';
import { FieldError } from '../../../shared/field-error/field-error';
import { Icon } from '../../../shared/icon/icon';
import { UI_TEXTS } from '../../../shared/ui-texts';
import { PeriodControl, PeriodFields } from '../period-fields';
import { TaskFilters } from '../task-filters';
import { PRIORITY_OPTIONS, STATUS_OPTIONS } from '../task.model';
import { SEARCH_MAX_LENGTH, SORT_CHOICES } from '../task-query';
import { ReportFacade, ReportFocus } from './report.facade';

/** The report screen, over the task screen: only the options of the PDF. */
@Component({
  selector: 'app-report-page',
  imports: [FormsModule, Banner, FieldError, Icon, PeriodFields],
  providers: [TaskFilters, ReportFacade],
  templateUrl: './report.page.html',
  styleUrl: './report.page.scss',
  host: {
    '(keydown.enter)': 'pressEnter($event)',
    '(document:keydown.escape)': 'pressEscape($event)',
  },
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class ReportPage {
  protected readonly report = inject(ReportFacade);
  protected readonly texts = UI_TEXTS;
  protected readonly statuses = STATUS_OPTIONS;
  protected readonly priorities = PRIORITY_OPTIONS;
  protected readonly sorts = SORT_CHOICES;
  protected readonly searchMaxLength = SEARCH_MAX_LENGTH;

  private readonly location = inject(Location);
  private readonly back = viewChild.required<ElementRef<HTMLElement>>('back');
  private readonly banner = viewChild('banner', { read: ElementRef<HTMLElement> });
  private readonly search = viewChild<ElementRef<HTMLElement>>('search');
  private readonly status = viewChild<ElementRef<HTMLElement>>('status');
  private readonly priority = viewChild<ElementRef<HTMLElement>>('priority');
  private readonly sort = viewChild<ElementRef<HTMLElement>>('sort');
  private readonly period = viewChild.required(PeriodFields);
  private readonly timeZone = viewChild<ElementRef<HTMLElement>>('timeZone');
  private readonly generateButton = viewChild<ElementRef<HTMLElement>>('generate');
  private readonly openPdf = viewChild<ElementRef<HTMLElement>>('openPdf');
  private readonly targets: Record<ReportFocus, () => ElementRef<HTMLElement> | undefined> = {
    search: this.search,
    status: this.status,
    priority: this.priority,
    sort: this.sort,
    dateField: () => this.periodControl('dateField'),
    dateFrom: () => this.periodControl('dateFrom'),
    dateTo: () => this.periodControl('dateTo'),
    timeZone: this.timeZone,
    generate: this.generateButton,
    openPdf: this.openPdf,
  };
  private leaving = false;

  constructor() {
    this.report.start(inject(TaskFilters, { skipSelf: true }));
    // On the phone, focusing the search would bring the keyboard up.
    afterNextRender(() => {
      const first = isDesktop() ? this.search()! : this.back();
      first.nativeElement.focus();
    });
    // After the render, when the fields are enabled again and the link is there.
    afterRenderEffect(() => {
      const request = this.report.focusRequest();
      if (request) this.targets[request.target]()?.nativeElement.focus();
    });
    afterRenderEffect(() => this.banner()?.nativeElement.scrollIntoView({ block: 'nearest' }));
  }

  private periodControl(name: PeriodControl): ElementRef<HTMLElement> {
    return this.period().control(name);
  }

  protected pressGenerate({ detail }: MouseEvent): void {
    // The second click of a double click: a fast report would be asked for twice.
    if (detail <= 1) this.report.generate();
  }

  /** Enter on a field generates; on a button or a link it presses it. A held key counts once. */
  protected pressEnter(event: Event): void {
    const { target, repeat } = event as KeyboardEvent;
    const isField = target instanceof HTMLInputElement || target instanceof HTMLSelectElement;
    if (!isField && !repeat) return;
    event.preventDefault();
    if (!repeat) this.report.generate();
  }

  protected pressEscape(event: Event): void {
    // Otherwise the browser would also empty the search field.
    event.preventDefault();
    if ((event as KeyboardEvent).repeat) return;
    if (this.report.generating()) this.report.cancel();
    else this.leave();
  }

  /** Once: a second step back would leave the task screen too. */
  protected leave(): void {
    if (this.leaving) return;
    this.leaving = true;
    this.report.cancel();
    this.location.back();
  }
}
