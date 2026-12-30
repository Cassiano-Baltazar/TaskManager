import { ComponentFixture, TestBed } from '@angular/core/testing';
import { PeriodFields } from './period-fields';

describe('PeriodFields', () => {
  let fixture: ComponentFixture<PeriodFields>;

  beforeEach(() => vi.stubGlobal('matchMedia', () => ({ matches: true })));
  afterEach(() => vi.unstubAllGlobals());

  async function show(inputs: Record<string, unknown> = {}) {
    fixture = TestBed.createComponent(PeriodFields);
    const all = {
      idPrefix: 'period',
      dateField: 'created',
      from: { day: '' },
      to: { day: '' },
      ...inputs,
    };
    for (const [name, value] of Object.entries(all)) fixture.componentRef.setInput(name, value);
    await fixture.whenStable();
  }

  const host = () => fixture.nativeElement as HTMLElement;
  const find = <E extends HTMLElement = HTMLElement>(selector: string) =>
    host().querySelector<E>(selector)!;

  it('is a group named Period with Date, From and To', async () => {
    await show();

    expect(find('[role="group"]').getAttribute('aria-label')).toBe('Period');
    expect(Array.from(host().querySelectorAll('label'), (label) => label.textContent)).toEqual([
      'Date',
      'From',
      'To',
    ]);
    expect(Array.from(find<HTMLSelectElement>('select').options, (option) => option.text)).toEqual([
      'Created',
      'Finished',
    ]);
    expect(find('#period-from').getAttribute('aria-describedby')).toBeNull();
  });

  it('ties the error to the dates in error and announces it', async () => {
    await show({ problem: { from: true, to: true, messages: ['Wrong order.'] } });

    const alert = find('[role="alert"]');
    expect(alert.textContent).toContain('Wrong order.');
    for (const id of ['#period-from', '#period-to']) {
      expect(find(id).getAttribute('aria-invalid')).toBe('true');
      expect(find(id).getAttribute('aria-describedby')).toBe(alert.id);
    }
  });

  it('marks only the date in error', async () => {
    await show({ problem: { from: false, to: true, messages: ['Bad end.'] } });

    expect(find('#period-from').getAttribute('aria-invalid')).toBe('false');
    expect(find('#period-to').getAttribute('aria-invalid')).toBe('true');
  });

  it('shows the note about UTC and ties it to the dates, after their error', async () => {
    await show({
      note: 'Days are in UTC.',
      problem: { from: true, to: false, messages: ['Bad start.'] },
    });

    expect(find('#period-note').textContent).toBe('Days are in UTC.');
    expect(find('#period-from').getAttribute('aria-describedby')).toBe('period-error period-note');
    expect(find('#period-to').getAttribute('aria-describedby')).toBe('period-note');
  });

  it('tells the day typed and its field', async () => {
    await show();
    const typed = vi.fn();
    fixture.componentInstance.dayTyped.subscribe(typed);

    const to = find<HTMLInputElement>('#period-to');
    to.value = '2026-12-31';
    to.dispatchEvent(new Event('input'));

    expect(typed).toHaveBeenCalledWith({ end: 'to', day: '2026-12-31' });
  });
});
