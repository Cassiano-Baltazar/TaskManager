import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { Icon } from '../icon/icon';

@Component({
  selector: 'app-field-error',
  imports: [Icon],
  template: `@if (message()) {
    <app-icon name="error" />
    <span>{{ message() }}</span>
  }`,
  styles: `
    :host {
      display: flex;
      align-items: center;
      gap: var(--space-1);
      color: var(--color-danger);
      font-size: var(--font-caption);
    }
    :host:empty {
      display: none;
    }
    app-icon {
      width: var(--size-icon-small);
      height: var(--size-icon-small);
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class FieldError {
  readonly message = input.required<string | null>();
}
