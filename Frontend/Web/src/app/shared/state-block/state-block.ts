import { ChangeDetectionStrategy, Component, input } from '@angular/core';

/** Title, message and the projected button of an empty or failed list. */
@Component({
  selector: 'app-state-block',
  template: `@if (headingLevel() === 3) {
      <h3 class="title">{{ heading() }}</h3>
    } @else {
      <h2 class="title">{{ heading() }}</h2>
    }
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
      margin: 0;
      font-size: var(--font-body);
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class StateBlock {
  readonly heading = input.required<string>();
  readonly message = input.required<string>();
  /** 3 inside something that has its own heading, like a column of the board. */
  readonly headingLevel = input<2 | 3>(2);
}
