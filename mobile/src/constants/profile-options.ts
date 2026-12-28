// Profile enum options: backend value (from docs/03-api) + i18n label.
// Keeping these here avoids drifting from the API contract.

import { t, type Key } from '@/i18n';

export type Option = { value: string; label: string };

export const SEX: Option[] = translateOptions([
  { value: 'male', labelKey: 'profile.sex.male' },
  { value: 'female', labelKey: 'profile.sex.female' },
]);

export const GOAL: Option[] = translateOptions([
  { value: 'lose_fat', labelKey: 'profile.goalOption.lose_fat' },
  { value: 'strength', labelKey: 'profile.goalOption.strength' },
  { value: 'performance', labelKey: 'profile.goalOption.performance' },
  { value: 'health', labelKey: 'profile.goalOption.health' },
  { value: 'rehab', labelKey: 'profile.goalOption.rehab' },
]);

export const LEVEL: Option[] = translateOptions([
  { value: 'beginner', labelKey: 'profile.level.beginner' },
  { value: 'intermediate', labelKey: 'profile.level.intermediate' },
  { value: 'advanced', labelKey: 'profile.level.advanced' },
]);

export const EQUIPMENT: Option[] = translateOptions([
  { value: 'home', labelKey: 'profile.equipment.home' },
  { value: 'gym', labelKey: 'profile.equipment.gym' },
]);

// Same 10 zones as backend/app/domain/rules/injury_zone_map.rb — only these
// exclude exercises from the generated training plan. `value` matches the
// Ruby map's keys (no accents; matching there is accent-insensitive anyway).
export const INJURY_AREAS: Option[] = translateOptions([
  { value: 'rodilla', labelKey: 'injuries.area.rodilla' },
  { value: 'tobillo', labelKey: 'injuries.area.tobillo' },
  { value: 'cadera', labelKey: 'injuries.area.cadera' },
  { value: 'isquiotibial', labelKey: 'injuries.area.isquiotibial' },
  { value: 'hombro', labelKey: 'injuries.area.hombro' },
  { value: 'muneca', labelKey: 'injuries.area.muneca' },
  { value: 'codo', labelKey: 'injuries.area.codo' },
  { value: 'lumbar', labelKey: 'injuries.area.lumbar' },
  { value: 'espalda', labelKey: 'injuries.area.espalda' },
  { value: 'cuello', labelKey: 'injuries.area.cuello' },
]);

// Closed multi-choice values (NUTRI-067). `value` must match
// backend/app/models/profile.rb — `Profile::DIET_PREFS` and
// `Profile::ALLERGIES` are the source of truth: keep both lists in sync.
// Labels live in the i18n dictionary (`profile.diet.*`, `profile.allergy.*`).
export type I18nOption = { value: string; labelKey: Key };

export const DIET_PREFS: I18nOption[] = [
  { value: 'vegetarian', labelKey: 'profile.diet.vegetarian' },
  { value: 'vegan', labelKey: 'profile.diet.vegan' },
  { value: 'gluten_free', labelKey: 'profile.diet.gluten_free' },
  { value: 'lactose_free', labelKey: 'profile.diet.lactose_free' },
];

export const ALLERGIES: I18nOption[] = [
  { value: 'huevo', labelKey: 'profile.allergy.huevo' },
  { value: 'lactosa', labelKey: 'profile.allergy.lactosa' },
  { value: 'frutos_secos', labelKey: 'profile.allergy.frutos_secos' },
  // Fish and shellfish: the backend groups both under `marisco`.
  { value: 'marisco', labelKey: 'profile.allergy.marisco' },
  { value: 'gluten', labelKey: 'profile.allergy.gluten' },
];

/** Resolves the i18n labels of closed options. */
export function translateOptions(options: I18nOption[]): Option[] {
  return options.map(({ value, labelKey }) => ({ value, label: t(labelKey) }));
}

/** Keeps only the stored values the closed list knows (unknown ones cannot be shown as a chip). */
export function knownValues(values: readonly string[] | null | undefined, options: I18nOption[]): string[] {
  return (values ?? []).filter((value) => options.some((option) => option.value === value));
}
