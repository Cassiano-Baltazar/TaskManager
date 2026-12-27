import { ChangeDetectionStrategy, Component, input } from '@angular/core';

/** Title, message and the projected button of an empty or failed list. */
@Component({
  selector: 'app-state-block',
  template: `<h2 class="title">{{ heading() }}</h2>
    <p class="muted">{{ message() }}</p>
    <ng-content />`,
  styles: `
    :host {
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: var(--space-3);
      padding: var(--space-6);
      text-align: center;
    }
    .title {
      font-size: var(--font-body);
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class StateBlock {
  readonly heading = input.required<string>();
  readonly message = input.required<string>();
}
