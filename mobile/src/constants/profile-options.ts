// Profile enum options: Spanish label + backend value (from docs/03-api).
// Keeping these here avoids drifting from the API contract.

import { t, type Key } from '@/i18n';

export type Option = { value: string; label: string };

export const SEX: Option[] = [
  { value: 'male', label: 'Hombre' },
  { value: 'female', label: 'Mujer' },
];

export const GOAL: Option[] = [
  { value: 'lose_fat', label: 'Perder grasa' },
  { value: 'strength', label: 'Fuerza' },
  { value: 'performance', label: 'Rendimiento' },
  { value: 'health', label: 'Salud' },
  { value: 'rehab', label: 'Readaptación' },
];

export const SPORT: Option[] = [
  { value: 'trail', label: 'Trail' },
  { value: 'road', label: 'Asfalto' },
  { value: 'strength', label: 'Fuerza' },
];

export const LEVEL: Option[] = [
  { value: 'beginner', label: 'Principiante' },
  { value: 'intermediate', label: 'Intermedio' },
  { value: 'advanced', label: 'Avanzado' },
];

export const EQUIPMENT: Option[] = [
  { value: 'home', label: 'Casa' },
  { value: 'gym', label: 'Gimnasio' },
];

// Same 10 zones as backend/app/domain/rules/injury_zone_map.rb — only these
// exclude exercises from the generated training plan. `value` matches the
// Ruby map's keys (no accents; matching there is accent-insensitive anyway).
export const INJURY_AREAS: Option[] = [
  { value: 'rodilla', label: 'Rodilla' },
  { value: 'tobillo', label: 'Tobillo' },
  { value: 'cadera', label: 'Cadera' },
  { value: 'isquiotibial', label: 'Isquiotibial' },
  { value: 'hombro', label: 'Hombro' },
  { value: 'muneca', label: 'Muñeca' },
  { value: 'codo', label: 'Codo' },
  { value: 'lumbar', label: 'Lumbar' },
  { value: 'espalda', label: 'Espalda' },
  { value: 'cuello', label: 'Cuello' },
];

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
