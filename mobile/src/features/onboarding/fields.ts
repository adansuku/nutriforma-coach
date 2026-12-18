// Profile form fields shared by the onboarding wizard and the edit screen:
// the draft the inputs hold, its numeric parsing and the accepted ranges.
import type { Profile, ProfileUpdate } from '@/api/profile';
import { ALLERGIES, DIET_PREFS, knownValues } from '@/constants/profile-options';
import { t, type Key } from '@/i18n';

// Strings while editing, converted on submit. Diet and allergies are arrays of
// closed values (NUTRI-067).
export type Draft = {
  age: string; sex: string | null; weight: string; height: string;
  goal: string | null; sport: string | null; level: string | null;
  days_per_week: string; session_minutes: string; equipment: string | null;
  body_fat_pct: string; diet_prefs: string[]; allergies: string[]; food_aversions: string;
  secondary_goal: string;
};

export type DraftKey = keyof Draft;
export type MultiKey = 'diet_prefs' | 'allergies';
export type SingleKey = Exclude<DraftKey, MultiKey>;
export type NumericKey = 'age' | 'weight' | 'height' | 'days_per_week' | 'session_minutes' | 'body_fat_pct';

export const FOOD_AVERSIONS_MAX = 1000;
export const SECONDARY_GOAL_MAX = 1000;

export const EMPTY_DRAFT: Draft = {
  age: '', sex: null, weight: '', height: '', goal: null, sport: null, level: null,
  days_per_week: '', session_minutes: '', equipment: null, body_fat_pct: '', diet_prefs: [], allergies: [], food_aversions: '', secondary_goal: '',
};

type Range = { min: number; max: number; integer?: boolean; optional?: boolean; message: Key };

export const RANGES: Record<NumericKey, Range> = {
  age: { min: 14, max: 100, integer: true, message: 'fields.ageRange' },
  weight: { min: 30, max: 300, message: 'fields.weightRange' },
  height: { min: 120, max: 230, message: 'fields.heightRange' },
  days_per_week: { min: 1, max: 7, integer: true, message: 'fields.daysRange' },
  session_minutes: { min: 10, max: 180, integer: true, message: 'fields.minutesRange' },
  body_fat_pct: { min: 3, max: 60, optional: true, message: 'fields.bodyFatRange' },
};

export function isNumericKey(key: DraftKey): key is NumericKey {
  return key in RANGES;
}

/** Parses what the athlete typed; both comma and dot work as decimal mark. */
export function parseNumber(value: string): number {
  return Number(value.replace(',', '.'));
}

/** An empty value is only valid for an optional field. */
export function isValidNumber(key: NumericKey, value: string): boolean {
  const { min, max, integer, optional } = RANGES[key];
  if (value === '') return Boolean(optional);
  const number = parseNumber(value);

  return Number.isFinite(number) && number >= min && number <= max && (!integer || Number.isInteger(number));
}

/**
 * Message with the accepted values for an invalid input, else null. An empty
 * required field only counts with `emptyIsError` (the edit screen, where it
 * was filled before; the wizard starts empty and must not nag).
 */
export function rangeError(key: NumericKey, value: string, { emptyIsError = false } = {}): string | null {
  if (isValidNumber(key, value) || (value === '' && !emptyIsError)) return null;
  const { min, max, message } = RANGES[key];

  return t(message, { min, max });
}

// Stored diet/allergy values the closed lists do not know are dropped: they
// cannot show as a chip. They stay stored unless that field is changed.
export function draftFromProfile(profile: Profile): Draft {
  return {
    age: profile.age?.toString() ?? '',
    sex: profile.sex,
    weight: profile.weight?.toString() ?? '',
    height: profile.height?.toString() ?? '',
    goal: profile.goal,
    sport: profile.sport,
    level: profile.level,
    days_per_week: profile.days_per_week?.toString() ?? '',
    session_minutes: profile.session_minutes?.toString() ?? '',
    equipment: profile.equipment,
    body_fat_pct: profile.body_fat_pct?.toString() ?? '',
    diet_prefs: knownValues(profile.diet_prefs, DIET_PREFS),
    allergies: knownValues(profile.allergies, ALLERGIES),
    food_aversions: profile.food_aversions ?? '',
    secondary_goal: profile.secondary_goal ?? '',
  };
}

// Compares what would be saved, not the raw input: "75,0" equals "75".
export function sameValue(key: DraftKey, a: Draft, b: Draft): boolean {
  if (key === 'diet_prefs' || key === 'allergies') {
    return a[key].length === b[key].length && a[key].every((value) => b[key].includes(value));
  }
  if (key === 'food_aversions' || key === 'secondary_goal') return a[key].trim() === b[key].trim();
  if (!isNumericKey(key) || a[key] === '' || b[key] === '') return a[key] === b[key];

  return parseNumber(a[key]) === parseNumber(b[key]);
}

/** PUT payload with only `keys`. An emptied optional number clears it (null). */
export function changedPayload(draft: Draft, keys: DraftKey[]): ProfileUpdate {
  return Object.fromEntries(
    keys.map((key) => {
      if (key === 'food_aversions' || key === 'secondary_goal') return [key, draft[key].trim() === '' ? null : draft[key].trim()];
      if (!isNumericKey(key)) return [key, draft[key]];

      return [key, draft[key] === '' ? null : parseNumber(draft[key])];
    }),
  ) as ProfileUpdate;
}
