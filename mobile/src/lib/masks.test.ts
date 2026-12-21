import {
  decimalsOf,
  formatDecimal,
  maskDate,
  maskTime,
  parseDecimal,
  sanitizeDecimal,
} from '@/lib/masks';

describe('maskDate', () => {
  it.each([
    ['', ''],
    ['1', '1'],
    ['15', '15'],
    ['150', '15/0'],
    ['1506', '15/06'],
    ['150620', '15/06/20'],
    ['15062027', '15/06/2027'],
    ['1506202799', '15/06/2027'],
    ['15-06-2027', '15/06/2027'],
    ['15/06/2027', '15/06/2027'],
    // A day or month that can only be one digit gets its zero (number pad).
    ['5', '05'],
    ['562027', '05/06/2027'],
    ['3', '3'],
    ['31', '31'],
    ['1', '1'],
    ['151', '15/1'],
    ['1512', '15/12'],
    // A typed separator closes a short part (hardware keyboard, paste).
    ['1/', '01'],
    ['1/6/2027', '01/06/2027'],
    ['3/1/2027', '03/01/2027'],
  ])('masks %p as %p', (typed, shown) => {
    expect(maskDate(typed)).toBe(shown);
  });

  it('drops the separator when the digit after it is deleted', () => {
    expect(maskDate('15/')).toBe('15');
  });
});

describe('maskTime', () => {
  it.each([
    ['', ''],
    ['8', '08'],
    ['830', '08:30'],
    ['2', '2'],
    ['1:', '01'],
    ['08', '08'],
    ['083', '08:3'],
    ['0830', '08:30'],
    ['08305', '08:30'],
    ['8.30', '08:30'],
    ['1.5', '01:5'],
    ['21:15', '21:15'],
  ])('masks %p as %p', (typed, shown) => {
    expect(maskTime(typed)).toBe(shown);
  });
});

describe('decimal helpers', () => {
  it('counts the decimals of a step', () => {
    expect(decimalsOf(0.1)).toBe(1);
    expect(decimalsOf(0.25)).toBe(2);
    expect(decimalsOf(1)).toBe(0);
  });

  it('keeps one mark and the allowed decimals while typing «81,5» or «81.5»', () => {
    expect(['8', '81', '81,', '81,5'].map((text) => sanitizeDecimal(text, 1))).toEqual(['8', '81', '81,', '81,5']);
    expect(sanitizeDecimal('81.55', 1)).toBe('81.5');
    expect(sanitizeDecimal('81,5,2', 1)).toBe('81,5');
    expect(sanitizeDecimal('8a1 kg', 1)).toBe('81');
    expect(sanitizeDecimal('81,5', 0)).toBe('81');
  });

  it('parses a comma or a dot, and nothing else', () => {
    expect(parseDecimal('81,5')).toBe(81.5);
    expect(parseDecimal('81.5')).toBe(81.5);
    expect(parseDecimal('81,')).toBe(81);
    expect(parseDecimal(',5')).toBe(0.5);
    expect(parseDecimal('')).toBeNull();
    expect(parseDecimal(',')).toBeNull();
    expect(parseDecimal('abc')).toBeNull();
  });

  it('shows the Spanish comma and no trailing zero', () => {
    expect(formatDecimal(81.5, 1)).toBe('81,5');
    expect(formatDecimal(81, 1)).toBe('81');
    expect(formatDecimal(81.6000000001, 1)).toBe('81,6');
  });
});
