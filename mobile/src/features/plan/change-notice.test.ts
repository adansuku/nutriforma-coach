import { announceChange, takeChange } from './change-notice';

describe('change notice', () => {
  it('is taken once, only by the screen of its kind', () => {
    announceChange('meal');
    expect(takeChange('exercise')).toBe(false);
    expect(takeChange('meal')).toBe(true);
    expect(takeChange('meal')).toBe(false);
  });
});
