import { UI_TEXTS } from '../../shared/ui-texts';

/** The rules of the period filter (contract 4.1.1, design system 4.12). */
export type DateField = 'created' | 'finished';
export type PeriodEnd = 'from' | 'to';

/** Days as YYYY-MM-DD; empty when not chosen. */
export interface Period {
  readonly dateField: DateField;
  readonly from: string;
  readonly to: string;
}

/** What is wrong with the days on screen. */
export interface PeriodProblem {
  readonly from: boolean;
  readonly to: boolean;
  readonly messages: readonly string[];
}

export const DATE_FIELD_CHOICES: readonly { value: DateField; label: string }[] = [
  { value: 'created', label: UI_TEXTS['list.columnCreated'] },
  { value: 'finished', label: UI_TEXTS['list.columnFinished'] },
];

export const NO_PERIOD: Period = { dateField: 'created', from: '', to: '' };

export const FIRST_DAY = '2000-01-01';
export const LAST_DAY = '2099-12-31';

/** A date input gives years such as 0002 while the year is typed. */
const FIRST_TYPED_YEAR = 1000;

export function hasDays({ from, to }: Period): boolean {
  return from !== '' || to !== '';
}

/** Without a day, the date chosen changes nothing. */
export function samePeriod(first: Period, second: Period): boolean {
  if (!hasDays(first) && !hasDays(second)) return true;
  return (
    first.dateField === second.dateField && first.from === second.from && first.to === second.to
  );
}

/** Null stands for a half typed date. */
export function isCompleteDay(day: string | null): day is string {
  return day !== null && (day === '' || yearOf(day) >= FIRST_TYPED_YEAR);
}

export function periodProblem(from: string | null, to: string | null): PeriodProblem | null {
  const badFrom = isOutOfRange(from);
  const badTo = isOutOfRange(to);
  if (badFrom || badTo) {
    const messages = [
      ...(badFrom ? [UI_TEXTS['validation.periodStart']] : []),
      ...(badTo ? [UI_TEXTS['validation.periodEnd']] : []),
    ];
    return { from: badFrom, to: badTo, messages };
  }
  // Both are in range or unfinished here, so their years have four digits and they compare as text.
  if (isCompleteDay(from) && isCompleteDay(to) && from !== '' && to !== '' && from > to) {
    return { from: true, to: true, messages: [UI_TEXTS['validation.periodOrder']] };
  }
  return null;
}

function isOutOfRange(day: string | null): boolean {
  if (!isCompleteDay(day) || day === '') return false;
  const year = yearOf(day);
  return year < yearOf(FIRST_DAY) || year > yearOf(LAST_DAY);
}

function yearOf(day: string): number {
  return Number(day.slice(0, day.indexOf('-')));
}
