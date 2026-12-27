import { Injectable, inject } from '@angular/core';
import { HttpStatus, toApiError } from '../../core/api/api-error';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS } from '../../shared/ui-texts';
import { TaskListFacade } from './task-list.facade';

/** What a failed change of one task does: a toast, and a reload when the list is out of date. */
@Injectable()
export class TaskFailures {
  private readonly list = inject(TaskListFacade);
  private readonly toasts = inject(ToastService);

  report(error: unknown, taskId: number): void {
    const { status, message } = toApiError(error);
    const gone = status === HttpStatus.notFound;
    this.toasts.error(gone ? UI_TEXTS['error.notFound'] : message);
    if (gone || status === HttpStatus.conflict) {
      this.list.reloadAfterChange({ taskId, focus: 'keep', lock: true });
    }
  }
}
