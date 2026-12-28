import { ChangeDetectionStrategy, Component, signal } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { ToastService } from '../toast/toast.service';
import { Modal } from './modal';

@Component({
  imports: [Modal],
  template: `<button type="button" id="opener">Open</button>
    @if (open()) {
      <app-modal labelledBy="title" [locked]="locked()" (dismissed)="open.set(false)">
        <h2 id="title">Title</h2>
        <input id="inside" />
      </app-modal>
    }`,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
class Host {
  readonly open = signal(false);
  readonly locked = signal(false);
}

describe('Modal', () => {
  let fixture: ComponentFixture<Host>;
  let host: HTMLElement;

  // jsdom has no modal dialogs.
  beforeAll(() => {
    HTMLDialogElement.prototype.showModal = function (this: HTMLDialogElement) {
      this.open = true;
    };
    HTMLDialogElement.prototype.close = function (this: HTMLDialogElement) {
      this.open = false;
    };
  });

  beforeEach(() => {
    fixture = TestBed.createComponent(Host);
    host = fixture.nativeElement;
    document.body.append(host);
    fixture.detectChanges();
  });

  afterEach(() => host.remove());

  const element = (selector: string) => host.querySelector<HTMLElement>(selector)!;

  const open = () => {
    element('#opener').focus();
    fixture.componentInstance.open.set(true);
    fixture.detectChanges();
    element('#inside').focus();
  };

  const pressEscape = () => {
    element('#inside').dispatchEvent(
      new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }),
    );
    fixture.detectChanges();
  };

  it('closes on Escape and gives the focus back', () => {
    open();

    pressEscape();

    expect(host.querySelector('dialog')).toBeNull();
    expect(document.activeElement).toBe(element('#opener'));
  });

  it('ignores Escape while locked', () => {
    open();
    fixture.componentInstance.locked.set(true);
    fixture.detectChanges();

    pressEscape();

    expect(host.querySelector('dialog')).not.toBeNull();
  });

  it('shows the toast inside itself, above its own content', () => {
    open();

    TestBed.inject(ToastService).error('Failed');
    fixture.detectChanges();

    expect(element('dialog .toast').textContent).toContain('Failed');
  });
});
