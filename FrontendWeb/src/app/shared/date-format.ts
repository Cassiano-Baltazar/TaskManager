import { Pipe, PipeTransform } from '@angular/core';
import { UI_TEXTS } from './ui-texts';

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/** `d MMM yyyy` in local time, English month names. */
export function formatListDate(iso: string | null): string {
  return withDate(
    iso,
    (date) => `${date.getDate()} ${MONTHS[date.getMonth()]} ${date.getFullYear()}`,
  );
}

/** `d MMM yyyy, HH:mm` in local time. */
export function formatEditorDate(iso: string | null): string {
  const twoDigits = (value: number) => String(value).padStart(2, '0');
  return withDate(
    iso,
    (date) =>
      `${formatListDate(iso)}, ${twoDigits(date.getHours())}:${twoDigits(date.getMinutes())}`,
  );
}

function withDate(iso: string | null, format: (date: Date) => string): string {
  const date = new Date(iso ?? '');
  return Number.isNaN(date.getTime()) ? UI_TEXTS['list.noDate'] : format(date);
}

@Pipe({ name: 'listDate' })
export class ListDatePipe implements PipeTransform {
  transform = formatListDate;
}

@Pipe({ name: 'editorDate' })
export class EditorDatePipe implements PipeTransform {
  transform = formatEditorDate;
}
