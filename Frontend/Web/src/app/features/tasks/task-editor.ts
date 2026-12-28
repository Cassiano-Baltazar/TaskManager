import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  afterRenderEffect,
  inject,
  viewChild,
} from '@angular/core';
import { ReactiveFormsModule } from '@angular/forms';
import { Banner } from '../../shared/banner/banner';
import { EditorDatePipe } from '../../shared/date-format';
import { FieldError } from '../../shared/field-error/field-error';
import { Icon } from '../../shared/icon/icon';
import { Modal } from '../../shared/modal/modal';
import { UI_TEXTS, format } from '../../shared/ui-texts';
import { StatusChip } from './chips';
import { EditorFocus, TaskEditorFacade } from './task-editor.facade';
import { DESCRIPTION_MAX_LENGTH, PRIORITIES, PRIORITY_LOOK } from './task.model';

@Component({
  selector: 'app-task-editor',
  imports: [ReactiveFormsModule, Banner, EditorDatePipe, FieldError, Icon, Modal, StatusChip],
  templateUrl: './task-editor.html',
  styleUrl: './task-editor.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TaskEditor {
  protected readonly editor = inject(TaskEditorFacade);
  protected readonly texts = UI_TEXTS;
  protected readonly format = format;
  protected readonly maxLength = DESCRIPTION_MAX_LENGTH;
  protected readonly priorities = PRIORITIES.map((value) => ({ value, ...PRIORITY_LOOK[value] }));

  private readonly description = viewChild.required<ElementRef<HTMLInputElement>>('description');
  private readonly saveButton = viewChild.required<ElementRef<HTMLButtonElement>>('saveButton');
  private readonly moveBackButton = viewChild<ElementRef<HTMLButtonElement>>('moveBackButton');
  private focused = false;

  constructor() {
    // Once, as soon as the form can be typed in.
    afterRenderEffect(() => {
      if (this.editor.loading() || this.focused) return;
      this.focused = true;
      this.focusDescription();
    });
    // After the render, when the form is enabled again.
    afterRenderEffect(() => {
      const request = this.editor.focusRequest();
      if (request) this.focus(request.target);
    });
  }

  private focusDescription(): void {
    this.description().nativeElement.focus();
  }

  private focus(target: EditorFocus): void {
    const elements = {
      description: this.description,
      save: this.saveButton,
      moveBack: this.moveBackButton,
    };
    elements[target]()?.nativeElement.focus();
  }
}
