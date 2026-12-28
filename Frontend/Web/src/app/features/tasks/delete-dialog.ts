import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  afterNextRender,
  inject,
  viewChild,
} from '@angular/core';
import { Modal } from '../../shared/modal/modal';
import { UI_TEXTS } from '../../shared/ui-texts';
import { TaskActionsFacade } from './task-actions.facade';

@Component({
  selector: 'app-delete-dialog',
  imports: [Modal],
  templateUrl: './delete-dialog.html',
  styles: `
    .message {
      overflow-wrap: anywhere;
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class DeleteDialog {
  protected readonly actions = inject(TaskActionsFacade);
  protected readonly texts = UI_TEXTS;
  private readonly cancel = viewChild.required<ElementRef<HTMLButtonElement>>('cancel');

  constructor() {
    afterNextRender(() => this.cancel().nativeElement.focus());
  }
}
