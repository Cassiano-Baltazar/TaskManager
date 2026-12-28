import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { Icon } from '../../shared/icon/icon';
import { UI_TEXTS } from '../../shared/ui-texts';
import { TaskListFacade } from './task-list.facade';

/** Its buttons are never natively disabled, which would drop the keyboard focus; the facade ignores the clicks. */
@Component({
  selector: 'app-pager',
  imports: [Icon],
  templateUrl: './pager.html',
  styleUrl: './pager.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class Pager {
  protected readonly list = inject(TaskListFacade);
  protected readonly texts = UI_TEXTS;
}
