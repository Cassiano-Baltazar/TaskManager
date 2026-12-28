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
import { isDesktop } from '../../shared/breakpoint';
import { Icon } from '../../shared/icon/icon';
import { UI_TEXTS } from '../../shared/ui-texts';
import { TaskEditorFacade } from './task-editor.facade';
import { TaskFilters } from './task-filters';
import { PRIORITIES, PRIORITY_LOOK, STATUSES, STATUS_LOOK } from './task.model';
import { SEARCH_MAX_LENGTH, SORT_OPTIONS, SortOption } from './task-query';
import { TaskView } from './task-view';
import { ViewMode } from './view-mode';

@Component({
  selector: 'app-task-toolbar',
  imports: [FormsModule, Icon],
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
  protected readonly statuses = STATUSES.map((value) => ({ value, ...STATUS_LOOK[value] }));
  protected readonly priorities = PRIORITIES.map((value) => ({ value, ...PRIORITY_LOOK[value] }));
  protected readonly sorts = Object.entries(SORT_OPTIONS).map(([value, { label }]) => ({
    value: value as SortOption,
    label,
  }));
  /** Phone layout only: on the desktop the filters are always shown. */
  protected readonly filtersOpen = signal(false);

  protected readonly searchMaxLength = SEARCH_MAX_LENGTH;
  private readonly search = viewChild.required<ElementRef<HTMLInputElement>>('search');

  constructor() {
    // The list opens right after signing in. On the phone, focus would bring the keyboard up.
    afterNextRender(() => {
      if (isDesktop()) this.search().nativeElement.focus();
    });
  }

  protected toggleFilters(): void {
    this.filtersOpen.update((open) => !open);
  }

  protected closeFilters(): void {
    this.filtersOpen.set(false);
  }
}
