import { ComponentFixture, TestBed } from '@angular/core/testing';
import { DateField, DayEntry } from './date-field';

describe('DateField', () => {
  let fixture: ComponentFixture<DateField>;
  let typed: (string | null)[];
  let cleared: number;
  let entered: number;
  let isDesktop: boolean;

  beforeEach(() => {
    isDesktop = true;
    vi.stubGlobal('matchMedia', () => ({ matches: isDesktop }));
  });

  afterEach(() => {
    fixture.nativeElement.remove();
    vi.unstubAllGlobals();
  });

  async function show(day: string | null = '', inputs: Record<string, unknown> = {}) {
    fixture = TestBed.createComponent(DateField);
    const all = {
      inputId: 'from',
      label: 'From',
      clearLabel: 'Clear From date',
      min: '2000-01-01',
      max: '2099-12-31',
      entry: { day } satisfies DayEntry,
      ...inputs,
    };
    for (const [name, value] of Object.entries(all)) fixture.componentRef.setInput(name, value);
    typed = [];
    cleared = entered = 0;
    fixture.componentInstance.typed.subscribe((value) => typed.push(value));
    fixture.componentInstance.cleared.subscribe(() => cleared++);
    fixture.componentInstance.entered.subscribe(() => entered++);
    document.body.append(fixture.nativeElement);
    await fixture.whenStable();
  }

  const host = () => fixture.nativeElement as HTMLElement;
  const input = () => host().querySelector('input')!;
  const clearButton = () => host().querySelector('button');
  const type = (value: string, badInput = false) => {
    Object.defineProperty(input(), 'validity', { value: { badInput }, configurable: true });
    input().value = value;
    input().dispatchEvent(new Event('input'));
  };
  const press = (key: string) => {
    const event = new KeyboardEvent('keydown', { key, bubbles: true, cancelable: true });
    input().dispatchEvent(event);
    return event;
  };

  it('is a labelled native date input with the limits of the calendar', async () => {
    await show('2026-12-01');

    expect(host().querySelector('label')!.htmlFor).toBe('from');
    expect([input().type, input().id, input().value]).toEqual(['date', 'from', '2026-12-01']);
    expect([input().min, input().max]).toEqual(['2000-01-01', '2099-12-31']);
  });

  it('tells a half typed date from an empty one', async () => {
    await show('2026-12-01');

    type('', true);
    expect(typed).toEqual([null]);

    type('');
    expect(typed).toEqual([null, '']);
  });

  it('has a clear button only with a date, out of the Tab order', async () => {
    await show();
    expect(clearButton()).toBeNull();

    fixture.componentRef.setInput('entry', { day: '2026-12-01' });
    await fixture.whenStable();

    expect(clearButton()!.getAttribute('aria-label')).toBe('Clear From date');
    expect(clearButton()!.title).toBe('Clear From date');
    expect(clearButton()!.tabIndex).toBe(-1);
  });

  it('empties the input, and stays on it, with the clear button', async () => {
    await show('2026-12-01');

    clearButton()!.click();

    expect(cleared).toBe(1);
    expect(input().value).toBe('');
    expect(document.activeElement).toBe(input());
  });

  it.each(['Delete', 'Backspace'])('empties the field with %s', async (key) => {
    await show('2026-12-01');

    const event = press(key);

    expect([cleared, input().value, event.defaultPrevented]).toEqual([1, '', true]);
  });

  it('applies on Enter without opening the calendar, and lets the key go on', async () => {
    await show('2026-12-01');
    const above = vi.fn();
    host().addEventListener('keydown', above);

    const event = press('Enter');

    expect([entered, event.defaultPrevented]).toEqual([1, true]);
    expect(above).toHaveBeenCalled();
  });

  it('shows the date it is given, and leaves alone one being typed', async () => {
    await show('2026-12-01');
    input().value = '2026-12-05';

    fixture.componentRef.setInput('entry', { day: null });
    await fixture.whenStable();
    expect(input().value).toBe('2026-12-05');

    fixture.componentRef.setInput('entry', { day: '' });
    await fixture.whenStable();
    expect(input().value).toBe('');
  });

  it('marks and describes the input in error', async () => {
    await show('', { invalid: true, describedBy: 'error-id' });

    expect(input().getAttribute('aria-invalid')).toBe('true');
    expect(input().getAttribute('aria-describedby')).toBe('error-id');
  });

  it('opens the calendar by a tap on the field on the phone only', async () => {
    await show('2026-12-01');
    const showPicker = vi.fn();
    input().showPicker = showPicker;

    input().click();
    expect(showPicker).not.toHaveBeenCalled();

    isDesktop = false;
    input().click();
    expect(showPicker).toHaveBeenCalledOnce();
  });

  it.each(['Delete', 'Backspace'])(
    'leaves and re-enters the input with %s, so typing starts at the first part',
    async (key) => {
      await show('2026-12-01');
      input().focus();
      const events: string[] = [];
      input().addEventListener('blur', () => events.push('blur'));
      input().addEventListener('focus', () => events.push('focus'));

      press(key);

      expect(events).toEqual(['blur', 'focus']);
      expect([typed, entered, cleared]).toEqual([[], 0, 1]);
    },
  );

  it('counts a held Enter once', async () => {
    await show('2026-12-01');

    const event = new KeyboardEvent('keydown', { key: 'Enter', repeat: true, cancelable: true });
    input().dispatchEvent(event);

    expect([entered, event.defaultPrevented]).toEqual([0, true]);
  });

  it('fades the clear button of a disabled field, and only once', async () => {
    await show('2026-12-01');
    document.documentElement.style.setProperty('--opacity-disabled', '0.5');
    const fieldset = document.createElement('fieldset');
    fieldset.disabled = true;
    document.body.append(fieldset);
    fieldset.append(host());
    const opacity = (element: Element) => getComputedStyle(element).opacity;

    // On the button itself: an ancestor faded too would leave it at a quarter.
    expect([clearButton()!.parentElement!, host(), clearButton()!].map(opacity)).toEqual([
      '1',
      '1',
      '0.5',
    ]);
    fieldset.remove();
    document.documentElement.style.removeProperty('--opacity-disabled');
  });

  /** jsdom holds no half typed date, so what counts is whether the field is written to. */
  const writesToInput = () => {
    const write = vi.fn<(value: string) => void>();
    Object.defineProperty(input(), 'value', { get: () => '', set: write, configurable: true });
    return write;
  };
  const answer = async (day: string | null) => {
    fixture.componentRef.setInput('entry', { day });
    await fixture.whenStable();
  };

  it.each<[string, () => void]>([
    ['Delete', () => press('Delete')],
    ['the clear button', () => clearButton()!.click()],
  ])('does not write again over what is typed after %s', async (_name, empty) => {
    await show('2026-12-01');
    empty();
    const write = writesToInput();

    // The page takes a moment to answer, and digits may be in the field by then.
    await answer('');

    expect(write).not.toHaveBeenCalled();
  });

  it('drops a half typed date from outside, also after a clear that changed nothing', async () => {
    await show('');
    press('Delete');
    input().blur();
    const write = writesToInput();

    await answer('');

    expect(write).toHaveBeenCalledWith('');
  });

  it('tells the return to the date it was given', async () => {
    await show('2026-12-01');

    type('2026-12-02');
    type('2026-12-01');

    expect(typed).toEqual(['2026-12-02', '2026-12-01']);
  });
});
