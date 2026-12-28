import { formatWeight } from './format';

describe('formatWeight', () => {
  it('keeps at most one decimal and uses a comma', () => {
    expect(formatWeight(78)).toBe('78');
    expect(formatWeight(78.4)).toBe('78,4');
    expect(formatWeight(78.04)).toBe('78');
    expect(formatWeight(30)).toBe('30');
  });
});
