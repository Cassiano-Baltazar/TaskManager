import { TestBed } from '@angular/core/testing';
import { ToastOutlet } from './toast-outlet';
import { ToastService } from './toast.service';

describe('ToastOutlet', () => {
  it('gives the focus back to where it was when its button closes it', async () => {
    const field = document.createElement('input');
    const fixture = TestBed.createComponent(ToastOutlet);
    document.body.append(field, fixture.nativeElement);
    const toasts = TestBed.inject(ToastService);
    toasts.error('Failed');
    await fixture.whenStable();
    const close = fixture.nativeElement.querySelector('button') as HTMLButtonElement;
    field.focus();

    close.focus();
    close.click();

    expect(toasts.toast()).toBeNull();
    expect(document.activeElement).toBe(field);
    field.remove();
  });
});
