import type { MealTimes, MealType } from '@/api/profile';

/** Order of the fields in the form: the order of a normal day. */
export const MEAL_TIME_SLOTS: MealType[] = ['breakfast', 'lunch', 'snack', 'dinner'];

export type MealTimesDraft = Record<MealType, string>;

/**
 * "8:00", "08:00" or "8.00" -> "08:00"; anything else (empty, "25:00",
 * "8:7") -> null. The backend only accepts strict "HH:MM", so the form sends
 * the normalised value.
 */
export function normalizeMealTime(value: string): string | null {
  const match = /^(\d{1,2})[:.](\d{2})$/.exec(value.trim());
  if (!match) return null;
  const hours = Number(match[1]);
  const minutes = Number(match[2]);
  if (hours > 23 || minutes > 59) return null;

  return `${String(hours).padStart(2, '0')}:${match[2]}`;
}

/** Form draft from the profile; missing slots start empty. */
export function draftFrom(mealTimes: Partial<MealTimes> | undefined): MealTimesDraft {
  return {
    breakfast: mealTimes?.breakfast ?? '',
    lunch: mealTimes?.lunch ?? '',
    snack: mealTimes?.snack ?? '',
    dinner: mealTimes?.dinner ?? '',
  };
}

export type MealTimesValidation =
  | { ok: true; values: MealTimes }
  | { ok: false; invalid: MealType[] };

/** Every slot must hold a valid time; returns the normalised payload or the wrong slots. */
export function validateMealTimes(draft: MealTimesDraft): MealTimesValidation {
  const values: Partial<MealTimes> = {};
  const invalid: MealType[] = [];
  for (const slot of MEAL_TIME_SLOTS) {
    const time = normalizeMealTime(draft[slot]);
    if (time) values[slot] = time;
    else invalid.push(slot);
  }
  if (invalid.length > 0) return { ok: false, invalid };

  return { ok: true, values: values as MealTimes };
}

/**
 * Only the slots whose time differs from the loaded schedule. The backend
 * merges `meal_times` as overrides, so resending an untouched default would
 * freeze it and later changes to the defaults would not reach this athlete.
 */
export function changedMealTimes(loaded: MealTimesDraft, values: MealTimes): Partial<MealTimes> {
  const changed: Partial<MealTimes> = {};
  for (const slot of MEAL_TIME_SLOTS) {
    if (normalizeMealTime(loaded[slot]) !== values[slot]) changed[slot] = values[slot];
  }

  return changed;
}
