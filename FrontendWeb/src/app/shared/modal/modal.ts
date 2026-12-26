import {
  AfterViewInit,
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  OnDestroy,
  input,
  output,
  viewChild,
} from '@angular/core';
import { ToastOutlet } from '../toast/toast-outlet';

/** Native modal dialog, open while it exists. Esc dismisses it unless it is locked. */
@Component({
  selector: 'app-modal',
  template: `<dialog
    #dialog
    class="modal"
    [class.modal--sheet]="sheet()"
    [attr.aria-labelledby]="labelledBy()"
    [attr.aria-describedby]="describedBy()"
    (cancel)="dismiss($event)"
    (close)="closedByBrowser()"
  >
    <ng-content />
    <!-- Outside the dialog a toast would be behind the scrim, and inert. -->
    <app-toast-outlet />
  </dialog>`,
  imports: [ToastOutlet],
  host: { '(keydown.escape)': 'dismiss($event)' },
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class Modal implements AfterViewInit, OnDestroy {
  readonly labelledBy = input.required<string>();
  readonly describedBy = input<string | null>(null);
  readonly locked = input(false);
  /** Full screen on the phone layout. */
  readonly sheet = input(false);
  readonly dismissed = output<void>();

  private readonly dialog = viewChild.required<ElementRef<HTMLDialogElement>>('dialog');

  private opener: Element | null = null;

  ngAfterViewInit(): void {
    this.opener = document.activeElement;
    this.dialog().nativeElement.showModal();
  }

  /** The dialog may already be out of the page, so the focus is given back by hand. */
  ngOnDestroy(): void {
    this.dialog().nativeElement.close();
    if (this.opener instanceof HTMLElement && this.opener.isConnected) this.opener.focus();
  }

  protected dismiss(event: Event): void {
    event.preventDefault();
    if (!this.locked()) this.dismissed.emit();
  }

  /** The browser may close a dialog despite the cancelled event, e.g. on a second Esc. */
  protected closedByBrowser(): void {
    if (this.locked()) this.dialog().nativeElement.showModal();
    else this.dismissed.emit();
  }
}
