import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { Icon } from '../icon/icon';
import { UI_TEXTS } from '../ui-texts';
import { ToastService } from './toast.service';

@Component({
  selector: 'app-toast-outlet',
  imports: [Icon],
  templateUrl: './toast-outlet.html',
  styleUrl: './toast-outlet.scss',
  // No box of its own, so it takes no room in the column of a dialog.
  host: { '[style.display]': '"contents"' },
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class ToastOutlet {
  protected readonly service = inject(ToastService);
  protected readonly texts = UI_TEXTS;
  private focusedBefore: EventTarget | null = null;

  protected rememberFocus({ relatedTarget }: FocusEvent): void {
    this.focusedBefore = relatedTarget;
  }

  /** The button goes away with its click, so the focus returns to where it was. */
  protected close(): void {
    this.service.dismiss();
    if (this.focusedBefore instanceof HTMLElement) this.focusedBefore.focus();
  }
}
