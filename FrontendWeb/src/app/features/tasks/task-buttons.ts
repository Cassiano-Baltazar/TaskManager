import { ChangeDetectionStrategy, Component, computed, inject, input } from '@angular/core';
import { Icon } from '../../shared/icon/icon';
import { UI_TEXTS, format } from '../../shared/ui-texts';
import { TaskActionsFacade } from './task-actions.facade';
import { TaskEditorFacade } from './task-editor.facade';
import { STATUS_ACTION, Task } from './task.model';

/** Status action, Edit and Delete of a row or a card. */
@Component({
  selector: 'app-task-buttons',
  host: { '[attr.data-task-id]': 'task().id' },
  imports: [Icon],
  templateUrl: './task-buttons.html',
  styles: `
    :host {
      display: flex;
      align-items: center;
      gap: var(--space-2);
    }
    .status-action {
      width: var(--width-status-action);
      margin-right: auto;
      padding: 0 var(--space-3);
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TaskButtons {
  readonly task = input.required<Task>();
  protected readonly actions = inject(TaskActionsFacade);
  protected readonly editor = inject(TaskEditorFacade);
  protected readonly texts = UI_TEXTS;
  protected readonly statusAction = computed(() => STATUS_ACTION[this.task().status]);
  protected readonly editLabel = computed(() => this.labelFor('action.editTask'));
  protected readonly deleteLabel = computed(() => this.labelFor('action.deleteTask'));

  /** The button becomes the opposite action, so the second click of a double click would undo the first. */
  protected advance({ detail }: MouseEvent): void {
    if (detail <= 1) this.actions.advance(this.task());
  }

  /** For the same reason, a held Enter counts once. */
  protected ignoreRepeat(event: Event): void {
    if ((event as KeyboardEvent).repeat) event.preventDefault();
  }

  /** A busy button stays focusable, so it has to ignore the clicks itself. */
  protected edit(): void {
    if (!this.actions.isBusy(this.task().id)) this.editor.openEdit(this.task().id);
  }

  private labelFor(key: 'action.editTask' | 'action.deleteTask'): string {
    return format(UI_TEXTS[key], { description: this.task().description });
  }
}
