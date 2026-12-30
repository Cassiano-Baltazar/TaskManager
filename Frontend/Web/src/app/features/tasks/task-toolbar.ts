import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  afterNextRender,
  inject,
  signal,
  viewChild,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { isDesktop } from '../../shared/breakpoint';
import { Icon } from '../../shared/icon/icon';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS } from '../../shared/ui-texts';
import { PeriodFields } from './period-fields';
import { TaskEditorFacade } from './task-editor.facade';
import { TaskFilters } from './task-filters';
import { PRIORITY_OPTIONS, STATUS_OPTIONS } from './task.model';
import { SEARCH_MAX_LENGTH, SORT_CHOICES } from './task-query';
import { TaskView } from './task-view';
import { ViewMode } from './view-mode';

@Component({
  selector: 'app-task-toolbar',
  imports: [FormsModule, Icon, PeriodFields],
  templateUrl: './task-toolbar.html',
  styleUrl: './task-toolbar.scss',
  host: { '(keydown.escape)': 'closeFilters()' },
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TaskToolbar {
  protected readonly filters = inject(TaskFilters);
  protected readonly view = inject(TaskView);
  protected readonly mode = inject(ViewMode);
  protected readonly editor = inject(TaskEditorFacade);
  protected readonly texts = UI_TEXTS;
  protected readonly statuses = STATUS_OPTIONS;
  protected readonly priorities = PRIORITY_OPTIONS;
  protected readonly sorts = SORT_CHOICES;
  /** Phone layout only: on the desktop the filters are always shown. */
  protected readonly filtersOpen = signal(false);

  protected readonly searchMaxLength = SEARCH_MAX_LENGTH;
  private readonly router = inject(Router);
  private readonly toasts = inject(ToastService);
  private readonly search = viewChild.required<ElementRef<HTMLInputElement>>('search');

  constructor() {
    // The list opens right after signing in. On the phone, focus would bring the keyboard up.
    afterNextRender(() => {
      if (isDesktop()) this.search().nativeElement.focus();
    });
  }

  /** The report screen is loaded on demand, so opening it can fail like any request. */
  protected openReport(): void {
    this.router.navigate(['/tasks/report']).catch(() => {
      this.toasts.error(UI_TEXTS['error.network']);
    });
  }

  /** The focus returns to this button from the report, where a held Enter would open it again. */
  protected ignoreRepeat(event: Event): void {
    if ((event as KeyboardEvent).repeat) event.preventDefault();
  }

  protected toggleFilters(): void {
    this.filtersOpen.update((open) => !open);
  }

  protected closeFilters(): void {
    this.filtersOpen.set(false);
  }
}
