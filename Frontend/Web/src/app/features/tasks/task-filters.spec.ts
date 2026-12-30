import { TestBed } from '@angular/core/testing';
import { UI_TEXTS } from '../../shared/ui-texts';
import { NO_PERIOD } from './period';
import { TaskStatus } from './task.model';
import { SEARCH_DELAY_MS, TaskFilters } from './task-filters';
import { MACHINE_TIME_ZONE, TaskZone } from './task-zone';

describe('TaskFilters, period', () => {
  let filters: TaskFilters;
  let applied: number;

  function setUp(machineZone = 'America/Sao_Paulo'): void {
    TestBed.configureTestingModule({
      providers: [TaskFilters, { provide: MACHINE_TIME_ZONE, useValue: machineZone }],
    });
    filters = TestBed.inject(TaskFilters);
    applied = 0;
    filters.applied.subscribe(() => applied++);
  }

  beforeEach(() => vi.useFakeTimers());
  afterEach(() => vi.useRealTimers());

  const wait = (time = SEARCH_DELAY_MS) => vi.advanceTimersByTime(time);
  const period = () => filters.selection().period;
  const fill = (from: string, to: string) => {
    filters.typeDay('from', from);
    filters.typeDay('to', to);
    wait();
  };

  it('starts empty, on the creation date', () => {
    setUp();

    expect(period()).toEqual(NO_PERIOD);
    expect(filters.hasFilters()).toBe(false);
    expect(filters.periodProblem()).toBeNull();
  });

  it('applies a typed day only 400 ms after the last change', () => {
    setUp();

    filters.typeDay('from', '2026-12-01');
    wait(SEARCH_DELAY_MS - 1);
    filters.typeDay('from', '2026-12-02');
    wait(SEARCH_DELAY_MS - 1);
    expect(applied).toBe(0);

    wait(1);

    expect(applied).toBe(1);
    expect(period()).toEqual({ dateField: 'created', from: '2026-12-02', to: '' });
  });

  it('applies at once on Enter, on a clear button and on a change of Date', () => {
    setUp();

    filters.typeDay('from', '2026-12-01');
    filters.applyPeriodNow();
    expect(applied).toBe(1);

    filters.setDateField('finished');
    expect(applied).toBe(2);
    expect(period().dateField).toBe('finished');

    filters.clearDay('from');
    expect(applied).toBe(3);
    expect(period().from).toBe('');

    wait();
    expect(applied).toBe(3);
  });

  it('asks for nothing when only Date changes', () => {
    setUp();

    filters.setDateField('finished');
    wait();

    expect(applied).toBe(0);
    expect(filters.dateField()).toBe('finished');
  });

  it.each([null, '0002-12-01'])('keeps the last period, without a word, on %s', (day) => {
    setUp();
    fill('2026-12-01', '2026-12-31');

    filters.typeDay('to', day);
    wait();

    expect(applied).toBe(1);
    expect(period().to).toBe('2026-12-31');
    expect(filters.periodProblem()).toBeNull();
  });

  it('tells a wrong order only when the wait ends, and takes it back at once', () => {
    setUp();
    fill('2026-12-01', '2026-12-31');

    filters.typeDay('from', '2027-01-01');
    expect(filters.periodProblem()).toBeNull();
    wait();

    expect(filters.periodProblem()!.messages).toEqual([UI_TEXTS['validation.periodOrder']]);
    expect(period().from).toBe('2026-12-01');
    expect(applied).toBe(1);

    filters.typeDay('from', '2026-12-05');
    expect(filters.periodProblem()).toBeNull();
    wait();
    expect(period().from).toBe('2026-12-05');
  });

  it('keeps the last valid period when search or a filter changes meanwhile', () => {
    setUp();
    fill('2026-12-01', '2026-12-31');
    fill('2100-01-01', '2026-12-31');

    filters.setStatus(TaskStatus.Done);
    filters.typeSearch('readme');
    wait();

    expect(period()).toEqual({ dateField: 'created', from: '2026-12-01', to: '2026-12-31' });
    expect(filters.periodProblem()!.messages).toEqual([UI_TEXTS['validation.periodStart']]);
  });

  it('counts the period once in the Filters button, whatever the days', () => {
    setUp();

    fill('2026-12-01', '2026-12-31');
    expect(filters.filtersLabel()).toBe('Filters (1)');

    filters.setStatus(TaskStatus.Done);
    expect(filters.filtersLabel()).toBe('Filters (2)');
  });

  it.each(['2026-12-01', '2100-01-01', null])('offers Clear filters with %s filled', (day) => {
    setUp();

    filters.typeDay('to', day);

    expect(filters.hasFilters()).toBe(true);
  });

  it('empties the period, its Date and its error with Clear filters', () => {
    setUp();
    filters.setDateField('finished');
    fill('2026-12-20', '2026-12-01');

    filters.clearFilters();
    wait();

    expect(filters.dateField()).toBe('created');
    expect(filters.from().day).toBe('');
    expect(filters.to().day).toBe('');
    expect(filters.periodProblem()).toBeNull();
    expect(period()).toEqual(NO_PERIOD);
    expect(applied).toBe(1);
  });

  it('gives what is on screen, applied or not, with a half typed day as empty', () => {
    setUp();
    filters.setDateField('finished');
    filters.typeDay('from', '2026-12-20');
    filters.typeDay('to', null);

    expect(filters.periodOnScreen()).toEqual({
      dateField: 'finished',
      from: '2026-12-20',
      to: '',
    });
  });

  it('says the days are in UTC while a period is applied and the zone is not known', () => {
    setUp('');
    expect(filters.showsUtcNote()).toBe(false);

    fill('2026-12-01', '');

    expect(filters.showsUtcNote()).toBe(true);
  });

  it('says it too once the API refuses the zone of the machine', () => {
    setUp();
    fill('2026-12-01', '');
    expect(filters.showsUtcNote()).toBe(false);

    TestBed.inject(TaskZone).refuse();

    expect(filters.showsUtcNote()).toBe(true);
  });

  it('gives a year still being typed as an empty day', () => {
    setUp();
    filters.typeDay('from', '0002-12-01');
    filters.typeDay('to', '2026-12-31');

    expect(filters.periodOnScreen()).toEqual({ ...NO_PERIOD, to: '2026-12-31' });
  });
});
