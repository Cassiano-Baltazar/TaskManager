import { ChangeDetectionStrategy, Component, computed, inject, input } from '@angular/core';
import { Icon } from '../../shared/icon/icon';
import { UI_TEXTS, format } from '../../shared/ui-texts';
import { TaskActionsFacade } from './task-actions.facade';
import { TaskEditorFacade } from './task-editor.facade';
import { Task } from './task.model';

/** Edit and Delete of a task. Busy buttons stay focusable, and the facades ignore them. */
@Component({
  selector: 'app-task-icon-buttons',
  imports: [Icon],
  template: `@let busy = actions.isBusy(task().id);
    <button
      type="button"
      data-edit
      class="icon-btn"
      [attr.aria-disabled]="busy"
      [title]="texts['action.edit']"
      [attr.aria-label]="editLabel()"
      (click)="edit()"
    >
      <app-icon name="edit" />
    </button>
    <button
      type="button"
      data-delete
      class="icon-btn"
      [attr.aria-disabled]="busy"
      [title]="texts['action.delete']"
      [attr.aria-label]="deleteLabel()"
      (click)="actions.askToDelete(task())"
    >
      <app-icon name="delete" />
    </button>`,
  styles: `
    :host {
      display: flex;
      gap: var(--space-2);
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TaskIconButtons {
  readonly task = input.required<Task>();
  protected readonly actions = inject(TaskActionsFacade);
  private readonly editor = inject(TaskEditorFacade);
  protected readonly texts = UI_TEXTS;
  protected readonly editLabel = computed(() => this.labelFor('action.editTask'));
  protected readonly deleteLabel = computed(() => this.labelFor('action.deleteTask'));

  protected edit(): void {
    if (!this.actions.isBusy(this.task().id)) this.editor.openEdit(this.task().id);
  }

  private labelFor(key: 'action.editTask' | 'action.deleteTask'): string {
    return format(UI_TEXTS[key], { description: this.task().description });
  }
}
