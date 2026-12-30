import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  computed,
  effect,
  input,
  output,
  viewChild,
} from '@angular/core';
import { isDesktop } from '../breakpoint';
import { Icon } from '../icon/icon';

/** What a date field holds: YYYY-MM-DD, empty, or null while the date is half typed. */
export interface DayEntry {
  readonly day: string | null;
}

/** A native date input with a button that empties it (design system 3.16). */
@Component({
  selector: 'app-date-field',
  imports: [Icon],
  templateUrl: './date-field.html',
  styleUrl: './date-field.scss',
  host: { class: 'field' },
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class DateField {
  readonly inputId = input.required<string>();
  readonly label = input.required<string>();
  readonly clearLabel = input.required<string>();
  readonly min = input.required<string>();
  readonly max = input.required<string>();
  readonly entry = input.required<DayEntry>();
  readonly invalid = input(false);
  readonly describedBy = input<string | null>(null);

  readonly typed = output<string | null>();
  readonly cleared = output();
  readonly entered = output();

  readonly control = viewChild.required<ElementRef<HTMLInputElement>>('control');
  protected readonly hasDate = computed(() => this.entry().day !== '');

  constructor() {
    effect(() => {
      const { day } = this.entry();
      const field = this.control().nativeElement;
      // A half typed date is left alone.
      if (day === null) return;
      // So is an empty field with the focus: it is being typed in, and the page answers its Delete
      // or clear button late. An empty date over any other field drops the parts typed in it.
      const isTypedIn = day === '' && field.value === '' && document.activeElement === field;
      if (!isTypedIn && (day === '' || field.value !== day)) field.value = day;
    });
  }

  protected read(): void {
    const field = this.control().nativeElement;
    // Always told: the entry given may still be the one from before the last change.
    this.typed.emit(field.validity.badInput ? null : field.value);
  }

  protected press(event: KeyboardEvent): void {
    if (event.key === 'Enter') {
      // The browser would open its calendar.
      event.preventDefault();
      if (!event.repeat) this.entered.emit();
    } else if (event.key === 'Delete' || event.key === 'Backspace') {
      // The browser would empty only one part of the date.
      event.preventDefault();
      this.clear();
    }
  }

  protected clear(): void {
    const field = this.control().nativeElement;
    field.value = '';
    // Focus alone would leave the caret on the year, and the next date typed would all go there.
    field.blur();
    field.focus();
    this.cleared.emit();
  }

  /** On the phone the calendar icon gives way to the clear button, so the whole field opens it. */
  protected openPicker(): void {
    if (!isDesktop()) this.control().nativeElement.showPicker?.();
  }
}
