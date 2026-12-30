import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  computed,
  input,
  output,
  viewChild,
  viewChildren,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { DateField, DayEntry } from '../../shared/date-field/date-field';
import { FieldError } from '../../shared/field-error/field-error';
import { UI_TEXTS } from '../../shared/ui-texts';
import {
  DATE_FIELD_CHOICES,
  DateField as DateKind,
  FIRST_DAY,
  LAST_DAY,
  PeriodEnd,
  PeriodProblem,
} from './period';

export type PeriodControl = 'dateField' | 'dateFrom' | 'dateTo';

/** Date, From and To, with what is wrong with them. What is projected follows To. */
@Component({
  selector: 'app-period-fields',
  imports: [FormsModule, DateField, FieldError],
  templateUrl: './period-fields.html',
  styleUrl: './period-fields.scss',
  host: { '[class.period-row]': 'row()' },
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class PeriodFields {
  readonly idPrefix = input.required<string>();
  readonly dateField = input.required<DateKind>();
  readonly from = input.required<DayEntry>();
  readonly to = input.required<DayEntry>();
  readonly problem = input<PeriodProblem | null>(null);
  readonly dateFieldError = input<string | null>(null);
  readonly note = input<string | null>(null);
  /** One line on the desktop, as in the toolbar. */
  readonly row = input(false);

  readonly dateFieldChange = output<DateKind>();
  readonly dayTyped = output<{ end: PeriodEnd; day: string | null }>();
  readonly dayCleared = output<PeriodEnd>();
  readonly entered = output();

  protected readonly texts = UI_TEXTS;
  protected readonly choices = DATE_FIELD_CHOICES;
  protected readonly firstDay = FIRST_DAY;
  protected readonly lastDay = LAST_DAY;
  protected readonly errorId = computed(() => `${this.idPrefix()}-error`);
  protected readonly ends = computed(() => {
    const problem = this.problem();
    const ends = [
      {
        end: 'from' as const,
        entry: this.from(),
        label: UI_TEXTS['period.from'],
        clearLabel: UI_TEXTS['period.clearFrom'],
        invalid: problem?.from ?? false,
      },
      {
        end: 'to' as const,
        entry: this.to(),
        label: UI_TEXTS['period.to'],
        clearLabel: UI_TEXTS['period.clearTo'],
        invalid: problem?.to ?? false,
      },
    ];
    return ends.map((end) => ({ ...end, describedBy: this.describedBy(end.invalid) }));
  });

  protected readonly noteId = computed(() => `${this.idPrefix()}-note`);
  private readonly select = viewChild.required<ElementRef<HTMLSelectElement>>('select');
  private readonly days = viewChildren(DateField);

  control(name: PeriodControl): ElementRef<HTMLElement> {
    if (name === 'dateField') return this.select();
    return this.days()[name === 'dateFrom' ? 0 : 1].control();
  }

  private describedBy(invalid: boolean): string | null {
    const ids = [invalid ? this.errorId() : null, this.note() ? this.noteId() : null];
    return ids.filter((id) => id !== null).join(' ') || null;
  }
}
