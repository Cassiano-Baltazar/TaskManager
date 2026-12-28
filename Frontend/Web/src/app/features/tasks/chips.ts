import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { PRIORITY_LOOK, STATUS_LOOK, TaskPriority, TaskStatus } from './task.model';
import { Icon } from '../../shared/icon/icon';

const TEMPLATE = `<app-icon [name]="look().icon" />{{ look().label }}`;

/** Filled chip. */
@Component({
  selector: 'app-status-chip',
  imports: [Icon],
  template: TEMPLATE,
  host: { '[class]': '"chip chip--status-" + look().tone' },
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class StatusChip {
  readonly status = input.required<TaskStatus>();
  protected readonly look = computed(() => STATUS_LOOK[this.status()]);
}

/** Outlined chip, so that it differs from the status in shape and not only in color. */
@Component({
  selector: 'app-priority-chip',
  imports: [Icon],
  template: TEMPLATE,
  host: { '[class]': '"chip chip--priority-" + look().tone' },
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class PriorityChip {
  readonly priority = input.required<TaskPriority>();
  protected readonly look = computed(() => PRIORITY_LOOK[this.priority()]);
}
