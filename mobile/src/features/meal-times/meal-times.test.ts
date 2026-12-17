import { changedMealTimes, draftFrom, normalizeMealTime, validateMealTimes } from './meal-times';

describe('normalizeMealTime', () => {
  it('accepts HH:MM and pads a one-digit hour', () => {
    expect(normalizeMealTime('08:00')).toBe('08:00');
    expect(normalizeMealTime('8:00')).toBe('08:00');
    expect(normalizeMealTime(' 21:30 ')).toBe('21:30');
    expect(normalizeMealTime('8.30')).toBe('08:30');
    expect(normalizeMealTime('00:00')).toBe('00:00');
    expect(normalizeMealTime('23:59')).toBe('23:59');
  });

  it('rejects anything that is not a time of day', () => {
    for (const value of ['', '25:00', '24:00', '12:60', '8:7', '0800', 'cena', '12:00:00']) {
      expect(normalizeMealTime(value)).toBeNull();
    }
  });
});

describe('validateMealTimes', () => {
  it('returns the normalised four times', () => {
    expect(validateMealTimes({ breakfast: '8:00', lunch: '14:00', snack: '17:30', dinner: '21:00' })).toEqual({
      ok: true,
      values: { breakfast: '08:00', lunch: '14:00', snack: '17:30', dinner: '21:00' },
    });
  });

  it('lists the wrong slots', () => {
    expect(validateMealTimes({ breakfast: '8:00', lunch: '', snack: '17:30', dinner: '25:00' })).toEqual({
      ok: false,
      invalid: ['lunch', 'dinner'],
    });
  });
});

describe('draftFrom', () => {
  it('prefills from the profile and leaves missing slots empty', () => {
    expect(draftFrom({ breakfast: '07:30' })).toEqual({ breakfast: '07:30', lunch: '', snack: '', dinner: '' });
    expect(draftFrom(undefined)).toEqual({ breakfast: '', lunch: '', snack: '', dinner: '' });
  });
});

describe('changedMealTimes', () => {
  const loaded = { breakfast: '08:00', lunch: '14:00', snack: '17:30', dinner: '21:00' };

  it('keeps only the slots that differ from the loaded schedule', () => {
    expect(changedMealTimes(loaded, { ...loaded, dinner: '20:30', breakfast: '07:30' })).toEqual({
      breakfast: '07:30',
      dinner: '20:30',
    });
  });

  it('is empty when nothing changed', () => {
    expect(changedMealTimes(loaded, { ...loaded })).toEqual({});
  });

  it('sends every slot that was empty in a profile without meal_times', () => {
    const values = { ...loaded };
    expect(changedMealTimes(draftFrom(undefined), values)).toEqual(values);
  });
});
