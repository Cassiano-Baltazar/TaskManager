import { formatEditorDate, formatListDate } from './date-format';

/** ISO text of a local wall clock time, so the tests pass in any time zone. */
const isoOfLocal = (month: number, day: number, hour = 0, minute = 0) =>
  new Date(2026, month, day, hour, minute).toISOString();

describe('date format', () => {
  it('formats the list date as d MMM yyyy', () => {
    expect(formatListDate(isoOfLocal(11, 26))).toBe('26 Dec 2026');
    expect(formatListDate(isoOfLocal(0, 5))).toBe('5 Jan 2026');
  });

  it('formats the editor date with a 24 hour time', () => {
    expect(formatEditorDate(isoOfLocal(8, 1, 9, 5))).toBe('1 Sep 2026, 09:05');
    expect(formatEditorDate(isoOfLocal(8, 1, 23, 59))).toBe('1 Sep 2026, 23:59');
  });

  it('shows the UTC time of the API in local time', () => {
    const local = new Date('2026-12-26T17:30:00.000Z');
    const time = `${String(local.getHours()).padStart(2, '0')}:${String(local.getMinutes()).padStart(2, '0')}`;

    expect(formatEditorDate('2026-12-26T17:30:00.000Z')).toContain(`, ${time}`);
  });

  it('shows a dash for a missing or unreadable date', () => {
    expect(formatListDate(null)).toBe('-');
    expect(formatEditorDate('not a date')).toBe('-');
  });
});
