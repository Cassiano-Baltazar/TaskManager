import { Injectable, inject } from '@angular/core';
import { HttpStatus, toApiError } from '../../core/api/api-error';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS } from '../../shared/ui-texts';
import { FocusRequest, TaskView } from './task-view';

/** What a failed change of one task does: a toast, and a reload when the view is out of date. */
@Injectable()
export class TaskFailures {
  private readonly view = inject(TaskView);
  private readonly toasts = inject(ToastService);

  report(error: unknown, taskId: number, focus: FocusRequest['focus'] = 'keep'): void {
    const { status, message } = toApiError(error);
    const gone = status === HttpStatus.notFound;
    this.toasts.error(gone ? UI_TEXTS['error.notFound'] : message);
    if (gone || status === HttpStatus.conflict) {
      this.view.reloadAfterChange({ taskId, focus, lock: true });
    }
  }
}
