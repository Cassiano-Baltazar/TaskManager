import { AbstractControl, ValidatorFn } from '@angular/forms';
import { UI_TEXTS } from '../../shared/ui-texts';
import { DESCRIPTION_MAX_LENGTH } from './task.model';

const hasControlCharacter = (text: string) => [...text].some((character) => character < ' ');

/** The rules of the API (contract 5), checked on the trimmed text. */
export const descriptionValidator: ValidatorFn = (control) => {
  // JavaScript trim removes the same characters as the trim of the API.
  const text = String(control.value ?? '').trim();
  const length = text.length;
  if (length === 0) return { required: true };
  if (hasControlCharacter(text)) return { controlCharacter: true };
  return length > DESCRIPTION_MAX_LENGTH ? { maxlength: true } : null;
};

export function descriptionError({ errors }: AbstractControl): string | null {
  if (!errors) return null;
  if (errors['required']) return UI_TEXTS['validation.descriptionRequired'];
  if (errors['controlCharacter']) return UI_TEXTS['validation.descriptionControl'];
  if (errors['maxlength']) return UI_TEXTS['validation.descriptionLength'];
  return errors['api'] as string;
}
