import { FormControl } from '@angular/forms';
import { descriptionError, descriptionValidator } from './description.validator';

describe('description validation', () => {
  const errorOf = (value: string) => descriptionError(new FormControl(value, descriptionValidator));

  it.each(['', '   '])('requires a text that is not blank: "%s"', (value) => {
    expect(errorOf(value)).toBe('Description is required.');
  });

  it('accepts 100 characters after trim and refuses 101', () => {
    expect(errorOf(`  ${'a'.repeat(100)}  `)).toBeNull();
    expect(errorOf('a'.repeat(101))).toBe('Description must be at most 100 characters.');
  });

  it('shows the message of the API', () => {
    const control = new FormControl('ok');
    control.setErrors({ api: 'Description must not contain control characters.' });

    expect(descriptionError(control)).toBe('Description must not contain control characters.');
  });

  it.each(['a\tb', 'a\u0001', '\u001Fa'])('refuses a control character: %j', (value) => {
    expect(errorOf(value)).toBe('Description must not contain control characters.');
  });

  it('accepts control characters that the trim removes, as the API does', () => {
    expect(errorOf('\t task \r\n')).toBeNull();
  });
});
