import { translateOptions, type Option } from '@/constants/profile-options';

// Substitution::REASONS is one shared backend enum; each screen only shows
// the subset that makes sense for its type (a meal has no "no_equipment").
export const EXERCISE_REASONS: Option[] = translateOptions([
  { value: 'disliked', labelKey: 'change.exerciseReason.disliked' },
  { value: 'no_equipment', labelKey: 'change.exerciseReason.no_equipment' },
  { value: 'injury', labelKey: 'change.exerciseReason.injury' },
  { value: 'no_time', labelKey: 'change.exerciseReason.no_time' },
  { value: 'other', labelKey: 'change.exerciseReason.other' },
]);

export const MEAL_REASONS: Option[] = translateOptions([
  { value: 'disliked', labelKey: 'change.mealReason.disliked' },
  { value: 'missing_ingredients', labelKey: 'change.mealReason.missing_ingredients' },
  { value: 'no_time', labelKey: 'change.mealReason.no_time' },
  { value: 'other', labelKey: 'change.mealReason.other' },
]);
