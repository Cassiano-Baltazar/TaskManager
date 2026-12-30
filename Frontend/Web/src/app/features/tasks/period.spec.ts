import { UI_TEXTS } from '../../shared/ui-texts';
import { NO_PERIOD, hasDays, isCompleteDay, periodProblem, samePeriod } from './period';

describe('period rules', () => {
  it('counts with one day, the other or both', () => {
    expect(hasDays(NO_PERIOD)).toBe(false);
    expect(hasDays({ ...NO_PERIOD, from: '2026-12-01' })).toBe(true);
    expect(hasDays({ ...NO_PERIOD, to: '2026-12-01' })).toBe(true);
  });

  it('takes the date chosen as nothing while there is no day', () => {
    expect(samePeriod(NO_PERIOD, { ...NO_PERIOD, dateField: 'finished' })).toBe(true);
    const december = { ...NO_PERIOD, from: '2026-12-01' };
    expect(samePeriod(december, { ...december, dateField: 'finished' })).toBe(false);
    expect(samePeriod(december, { ...december, to: '2026-12-31' })).toBe(false);
    expect(samePeriod(december, { ...december })).toBe(true);
  });

  it.each([
    ['', true],
    ['2026-12-01', true],
    ['1000-01-01', true],
    ['275760-01-01', true],
    ['0999-12-31', false],
    ['0002-12-01', false],
    [null, false],
  ])('takes %s as a finished day: %s', (day, complete) => {
    expect(isCompleteDay(day)).toBe(complete);
  });

  it.each([
    ['', ''],
    ['2000-01-01', '2099-12-31'],
    ['2026-12-01', '2026-12-01'],
    ['2026-12-01', ''],
    ['', '2026-12-01'],
    ['0002-12-01', '2026-12-01'],
    ['2026-12-31', null],
  ])('finds nothing wrong from "%s" to "%s"', (from, to) => {
    expect(periodProblem(from, to)).toBeNull();
  });

  it.each(['1999-12-31', '2100-01-01', '20260-01-01'])('refuses %s as out of range', (day) => {
    expect(periodProblem(day, '')).toEqual({
      from: true,
      to: false,
      messages: [UI_TEXTS['validation.periodStart']],
    });
    expect(periodProblem('', day)).toEqual({
      from: false,
      to: true,
      messages: [UI_TEXTS['validation.periodEnd']],
    });
  });

  it('names both days out of range', () => {
    expect(periodProblem('1999-01-01', '2100-01-01')!.messages).toEqual([
      UI_TEXTS['validation.periodStart'],
      UI_TEXTS['validation.periodEnd'],
    ]);
  });

  it('marks both days when From is after To', () => {
    expect(periodProblem('2026-12-20', '2026-12-01')).toEqual({
      from: true,
      to: true,
      messages: [UI_TEXTS['validation.periodOrder']],
    });
  });
});
