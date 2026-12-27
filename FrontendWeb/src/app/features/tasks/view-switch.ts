import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { UI_TEXTS } from '../../shared/ui-texts';
import { TaskViewName, ViewMode } from './view-mode';

@Component({
  selector: 'app-view-switch',
  host: { role: 'group', '[attr.aria-label]': "texts['view.label']" },
  template: `@for (option of options; track option.view) {
    <button
      type="button"
      class="segment"
      [attr.aria-pressed]="mode.view() === option.view"
      (click)="mode.select(option.view)"
    >
      {{ option.label }}
    </button>
  }`,
  styles: `
    :host {
      display: inline-flex;
    }
    .segment {
      width: var(--width-segment);
      height: var(--height-control);
      padding: 0;
      border: 1px solid var(--color-border-strong);
      background: var(--color-surface);
      color: var(--color-text);
      font: inherit;
      font-weight: bold;
      cursor: pointer;
    }
    .segment:first-child {
      border-radius: var(--radius-md) 0 0 var(--radius-md);
    }
    .segment:last-child {
      border-left: 0;
      border-radius: 0 var(--radius-md) var(--radius-md) 0;
    }
    .segment:active {
      background: var(--color-primary-subtle);
    }
    @media (hover: hover) {
      .segment:hover {
        background: var(--color-primary-subtle);
      }
    }
    .segment[aria-pressed='true'] {
      background: var(--color-primary);
      color: var(--color-on-primary);
    }
    .segment:focus-visible {
      outline: var(--focus-width) solid var(--color-primary);
      outline-offset: var(--focus-width);
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class ViewSwitch {
  protected readonly mode = inject(ViewMode);
  protected readonly texts = UI_TEXTS;
  protected readonly options: readonly { view: TaskViewName; label: string }[] = [
    { view: 'list', label: UI_TEXTS['view.list'] },
    { view: 'board', label: UI_TEXTS['view.board'] },
  ];
}
