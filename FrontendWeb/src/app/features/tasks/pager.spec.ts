import { TestBed } from '@angular/core/testing';
import { Pager } from './pager';
import { page, setUpTaskFacades, task } from './testing';

describe('Pager', () => {
  it('keeps its buttons focusable while they are off, and ignores the clicks', async () => {
    const api = setUpTaskFacades();
    const fixture = TestBed.createComponent(Pager);
    api.listRequest().flush(page([task()], 1, 2));
    await fixture.whenStable();
    const [previous, next] = Array.from<HTMLButtonElement>(
      fixture.nativeElement.querySelectorAll('button'),
    );
    const states = () =>
      [previous, next].map((button) => [button.disabled, button.getAttribute('aria-disabled')]);

    expect(states()).toEqual([
      [false, 'true'],
      [false, 'false'],
    ]);
    previous.click();
    api.http.expectNone(() => true);

    next.click();
    await fixture.whenStable();
    next.click();

    expect(states()).toEqual([
      [false, 'true'],
      [false, 'true'],
    ]);
    api.listRequest();
  });
});
