import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { Icon } from '../icon/icon';

@Component({
  selector: 'app-banner',
  imports: [Icon],
  template: `<app-icon [name]="kind()" /> <span>{{ text() }}</span> <ng-content />`,
  styles: `
    :host {
      display: flex;
      align-items: center;
      gap: var(--space-2);
      padding: var(--space-3);
      border-radius: var(--radius-sm);
    }
    :host(.banner--warning) {
      background: var(--color-warning-subtle);
      color: var(--color-warning);
    }
    :host(.banner--error) {
      background: var(--color-danger-subtle);
      color: var(--color-danger);
    }
  `,
  host: { role: 'alert', '[class]': '"banner--" + kind()' },
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class Banner {
  readonly kind = input.required<'warning' | 'error'>();
  readonly text = input.required<string>();
}
