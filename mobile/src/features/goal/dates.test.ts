import { checkDate, formatDisplayDate, parseDisplayDate } from './dates';

describe('goal dates', () => {
  const now = new Date(2026, 11, 18);

  it('parses day/month/year into ISO and rejects impossible dates', () => {
    expect(parseDisplayDate('15/06/2027')).toBe('2027-06-15');
    expect(parseDisplayDate('5-6-2027')).toBe('2027-06-05');
    expect(parseDisplayDate('31/02/2027')).toBeNull();
    expect(parseDisplayDate('hola')).toBeNull();
  });

  it('formats ISO for display', () => {
    expect(formatDisplayDate('2027-06-15')).toBe('15/06/2027');
  });

  it('requires a date strictly after today', () => {
    expect(checkDate('19/12/2026', now)).toBe('ok');
    expect(checkDate('18/12/2026', now)).toBe('past');
    expect(checkDate('17/12/2026', now)).toBe('past');
    expect(checkDate('32/12/2026', now)).toBe('invalid');
  });
});
