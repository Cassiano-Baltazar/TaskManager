import { DestroyRef, Injectable, computed, inject, signal } from '@angular/core';
import { takeUntilDestroyed, toSignal } from '@angular/core/rxjs-interop';
import { FormControl, FormGroup } from '@angular/forms';
import { Observable, Subscription, map } from 'rxjs';
import { ApiError, HttpStatus, firstMessage, toApiError } from '../../core/api/api-error';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS, format } from '../../shared/ui-texts';
import { descriptionError, descriptionValidator } from './description.validator';
import { TaskFailures } from './task-failures';
import { STATUS_LOOK, Task, TaskDraft, TaskPriority, TaskStatus } from './task.model';
import { TaskChange, TaskListFacade } from './task-list.facade';
import { TaskService } from './task.service';

export type EditorMode = 'create' | 'edit';
type Activity = 'idle' | 'loading' | 'saving' | 'movingBack';
export type EditorFocus = 'description' | 'save' | 'moveBack';

/** Screen logic of the task editor. */
@Injectable()
export class TaskEditorFacade {
  private readonly service = inject(TaskService);
  private readonly list = inject(TaskListFacade);
  private readonly toasts = inject(ToastService);
  private readonly failures = inject(TaskFailures);
  private readonly destroyRef = inject(DestroyRef);
  private loadRequest: Subscription | undefined;

  readonly form = new FormGroup({
    description: new FormControl('', { nonNullable: true, validators: descriptionValidator }),
    priority: new FormControl(TaskPriority.Low, { nonNullable: true }),
  });
  private readonly value = toSignal(
    this.form.valueChanges.pipe(map(() => this.form.getRawValue())),
    {
      initialValue: this.form.getRawValue(),
    },
  );

  private readonly mode = signal<EditorMode | null>(null);
  private readonly activity = signal<Activity>('idle');
  private readonly submitted = signal(false);
  /** The task as loaded from the API; null while creating or before it arrives. */
  readonly task = signal<Task | null>(null);
  readonly banner = signal<string | null>(null);

  /** Where to put the focus back after a change that did not happen. */
  readonly focusRequest = signal<{ target: EditorFocus } | null>(null);

  readonly isOpen = computed(() => this.mode() !== null);
  readonly isEdit = computed(() => this.mode() === 'edit');
  readonly loading = computed(() => this.activity() === 'loading');
  readonly saving = computed(() => this.activity() === 'saving');
  readonly movingBack = computed(() => this.activity() === 'movingBack');
  /** While a change is being sent the editor cannot be closed. */
  readonly locked = computed(() => this.saving() || this.movingBack());
  readonly title = computed(() => UI_TEXTS[this.isEdit() ? 'editor.titleEdit' : 'editor.titleNew']);
  readonly counter = computed(() =>
    format(UI_TEXTS['editor.counter'], { count: this.value().description.length }),
  );
  readonly canSave = computed(
    () => this.activity() === 'idle' && (!this.isEdit() || this.task() !== null),
  );
  readonly canMoveBackBeShown = computed(() => this.task()?.status === TaskStatus.Doing);
  readonly hasUnsavedChanges = computed(() => {
    const task = this.task();
    const { description, priority } = this.value();
    return task !== null && (description !== task.description || priority !== task.priority);
  });

  descriptionMessage(): string | null {
    const control = this.form.controls.description;
    const isShown = this.submitted() || control.hasError('api');
    return isShown ? descriptionError(control) : null;
  }

  openCreate(): void {
    this.open('create');
  }

  openEdit(id: number): void {
    this.open('edit');
    this.activity.set('loading');
    this.form.disable();
    this.loadRequest = this.service
      .get(id)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (task) => this.show(task),
        error: (error: unknown) => this.dismissWith(error, id),
      });
  }

  close(): void {
    if (this.locked()) return;
    this.loadRequest?.unsubscribe();
    this.mode.set(null);
  }

  save(): void {
    if (!this.canSave()) return;
    this.submitted.set(true);
    if (this.form.invalid) {
      this.focusRequest.set({ target: 'description' });
      return;
    }
    const task = this.task();
    const draft = this.draft();
    const request = task ? this.service.update(task.id, draft) : this.service.create(draft);
    const success = UI_TEXTS[task ? 'toast.updated' : 'toast.created'];
    const changed: TaskChange = { taskId: task?.id ?? null, focus: 'keep', lock: false };
    this.send('saving', request, success, changed, (error) => this.saveFailed(error));
  }

  moveBack(): void {
    const task = this.task();
    if (!task || !this.canMoveBackBeShown() || this.hasUnsavedChanges() || !this.canSave()) return;
    const success = format(UI_TEXTS['toast.status'], {
      status: STATUS_LOOK[TaskStatus.ToDo].label,
    });
    const request = this.service.changeStatus(task.id, TaskStatus.ToDo);
    const changed: TaskChange = { taskId: task.id, focus: 'status', lock: true };
    this.send('movingBack', request, success, changed, (error) => this.moveBackFailed(error));
  }

  private open(mode: EditorMode): void {
    this.loadRequest?.unsubscribe();
    this.mode.set(mode);
    this.activity.set('idle');
    this.task.set(null);
    this.banner.set(null);
    this.focusRequest.set(null);
    this.submitted.set(false);
    this.form.enable();
    this.form.reset();
  }

  private show(task: Task): void {
    this.form.enable();
    this.form.setValue({ description: task.description, priority: task.priority });
    this.task.set(task);
    this.activity.set('idle');
  }

  private draft(): TaskDraft {
    const { description, priority } = this.form.getRawValue();
    return { description: description.trim(), priority };
  }

  private send(
    activity: Activity,
    request: Observable<Task>,
    successText: string,
    changed: TaskChange,
    onError: (error: unknown) => void,
  ): void {
    this.banner.set(null);
    this.activity.set(activity);
    this.form.disable();
    request.pipe(takeUntilDestroyed(this.destroyRef)).subscribe({
      next: () => {
        this.settle();
        this.mode.set(null);
        this.toasts.success(successText);
        this.list.reloadAfterChange(changed);
      },
      // The form is enabled before the field errors are set, because enabling drops them.
      error: (error: unknown) => {
        this.settle();
        onError(error);
      },
    });
  }

  private settle(): void {
    this.activity.set('idle');
    this.form.enable();
  }

  private saveFailed(error: unknown): void {
    const apiError = toApiError(error);
    const task = this.task();
    if (task && apiError.status === HttpStatus.notFound) {
      this.dismissWith(error, task.id);
      return;
    }
    const isFieldError = this.showFieldError(apiError);
    if (!isFieldError) this.banner.set(firstMessage(apiError));
    this.focusRequest.set({ target: isFieldError ? 'description' : 'save' });
  }

  private moveBackFailed(error: unknown): void {
    const { status, message } = toApiError(error);
    if (status === HttpStatus.notFound || status === HttpStatus.conflict) {
      this.dismissWith(error, this.task()!.id);
      return;
    }
    this.banner.set(message);
    this.focusRequest.set({ target: 'moveBack' });
  }

  private dismissWith(error: unknown, taskId: number): void {
    this.mode.set(null);
    this.failures.report(error, taskId);
  }

  private showFieldError({ fieldErrors }: ApiError): boolean {
    const message = fieldErrors['description'];
    if (message) this.form.controls.description.setErrors({ api: message });
    return !!message;
  }
}
