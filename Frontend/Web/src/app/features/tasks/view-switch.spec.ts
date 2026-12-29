import { TestBed } from '@angular/core/testing';
import { ViewMode } from './view-mode';
import { ViewSwitch } from './view-switch';

describe('ViewSwitch', () => {
  beforeEach(() => localStorage.clear());
  // Specs share the storage: what stays here would fail the ones that expect it empty.
  afterEach(() => localStorage.clear());

  it('is a named group of two buttons that says which one is pressed', async () => {
    TestBed.configureTestingModule({ providers: [ViewMode] });
    const fixture = TestBed.createComponent(ViewSwitch);
    await fixture.whenStable();
    const host: HTMLElement = fixture.nativeElement;
    const buttons = Array.from(host.querySelectorAll('button'));
    const pressed = () => buttons.map((button) => button.getAttribute('aria-pressed'));

    expect([host.getAttribute('role'), host.getAttribute('aria-label')]).toEqual(['group', 'View']);
    expect(buttons.map((button) => button.textContent!.trim())).toEqual(['List', 'Board']);
    expect(pressed()).toEqual(['true', 'false']);

    buttons[1].click();
    await fixture.whenStable();

    expect(pressed()).toEqual(['false', 'true']);
    expect(TestBed.inject(ViewMode).view()).toBe('board');
  });
});
