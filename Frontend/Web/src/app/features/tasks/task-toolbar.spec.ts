import { ComponentFixture, TestBed } from '@angular/core/testing';
import { UI_TEXTS } from '../../shared/ui-texts';
import { SEARCH_DELAY_MS } from './task-filters';
import { TaskToolbar } from './task-toolbar';
import { MACHINE_TIME_ZONE } from './task-zone';
import { fail, page, setUpTaskFacades } from './testing';
import { ViewMode } from './view-mode';

describe('TaskToolbar, period', () => {
  let fixture: ComponentFixture<TaskToolbar>;
  let api: ReturnType<typeof setUpTaskFacades>;

  beforeEach(() => {
    vi.useFakeTimers();
    vi.stubGlobal('matchMedia', () => ({ matches: true }));
  });

  afterEach(() => {
    fixture.nativeElement.remove();
    vi.unstubAllGlobals();
    vi.useRealTimers();
  });

  function open(machineZone = 'America/Sao_Paulo'): void {
    TestBed.configureTestingModule({
      providers: [ViewMode, { provide: MACHINE_TIME_ZONE, useValue: machineZone }],
    });
    api = setUpTaskFacades();
    fixture = TestBed.createComponent(TaskToolbar);
    document.body.append(fixture.nativeElement);
    fixture.detectChanges();
    api.listRequest().flush(page());
  }

  const find = <E extends HTMLElement = HTMLInputElement>(selector: string) =>
    (fixture.nativeElement as HTMLElement).querySelector<E>(selector)!;
  const type = (selector: string, value: string) => {
    find(selector).value = value;
    find(selector).dispatchEvent(new Event('input'));
    fixture.detectChanges();
  };
  const press = (selector: string, key: string) => {
    find(selector).dispatchEvent(new KeyboardEvent('keydown', { key, cancelable: true }));
    fixture.detectChanges();
  };
  const wait = () => {
    vi.advanceTimersByTime(SEARCH_DELAY_MS);
    fixture.detectChanges();
  };
  const sent = () => {
    const request = api.listRequest();
    request.flush(page());
    fixture.detectChanges();
    return request.request.params;
  };
  const apply = (from: string, to = '') => {
    type('#period-from', from);
    type('#period-to', to);
    wait();
    return sent();
  };

  it('applies the days typed', () => {
    open();

    const params = apply('2026-12-01', '2026-12-31');

    expect([params.get('dateFrom'), params.get('dateTo')]).toEqual(['2026-12-01', '2026-12-31']);
  });

  it('applies the date chosen', () => {
    open();
    apply('2026-12-01');

    const select = find<HTMLSelectElement>('#period-field');
    select.selectedIndex = 1;
    select.dispatchEvent(new Event('change'));

    expect(sent().get('dateField')).toBe('finished');
  });

  it('applies at once on Enter in a date field', () => {
    open();
    type('#period-from', '2026-12-01');

    press('#period-from', 'Enter');

    expect(sent().get('dateFrom')).toBe('2026-12-01');
  });

  it('tries a failed load again on Enter in a date field', () => {
    open();
    type('#period-from', '2026-12-01');
    wait();
    fail(api.listRequest(), 500, 'x');

    press('#period-from', 'Enter');

    expect(sent().get('dateFrom')).toBe('2026-12-01');
  });

  it('asks for nothing on Enter while the period is wrong', () => {
    open();
    type('#period-from', '2100-01-01');

    press('#period-from', 'Enter');

    expect(api.listRequests()).toEqual([]);
  });

  it('empties a date with its clear button', () => {
    open();
    apply('2026-12-01', '2026-12-31');

    find<HTMLButtonElement>('[aria-label="Clear From date"]').click();
    fixture.detectChanges();

    const params = sent();
    expect([params.get('dateFrom'), params.get('dateTo')]).toEqual([null, '2026-12-31']);
  });

  it('shows what is wrong with the days', () => {
    open();

    type('#period-from', '2026-12-20');
    type('#period-to', '2026-12-01');
    wait();

    expect(api.listRequests()).toEqual([]);
    expect(find('[role="alert"]').textContent).toContain(UI_TEXTS['validation.periodOrder']);
  });

  it('says the days are in UTC, and ties that to both date fields', () => {
    open('');
    expect(find('#period-note')).toBeNull();

    apply('2026-12-01');

    expect(find('#period-note').textContent).toContain(UI_TEXTS['period.utcDays']);
    for (const id of ['#period-from', '#period-to']) {
      expect(find(id).getAttribute('aria-describedby')).toBe('period-note');
    }
  });

  it('offers Clear filters once a date is filled, and empties the fields with it', () => {
    open();
    type('#period-from', '2026-12-01');
    wait();
    sent();

    const clear = Array.from<HTMLButtonElement>(
      fixture.nativeElement.querySelectorAll('button'),
    ).find((button) => button.textContent!.trim() === UI_TEXTS['list.clearFilters'])!;
    clear.click();
    fixture.detectChanges();

    expect(sent().get('dateFrom')).toBeNull();
    expect(find('#period-from').value).toBe('');
  });
});
