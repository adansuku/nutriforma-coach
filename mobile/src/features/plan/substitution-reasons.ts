import type { Option } from '@/constants/profile-options';

// Substitution::REASONS is one shared backend enum; each screen only shows
// the subset that makes sense for its type (a meal has no "no_equipment").
export const EXERCISE_REASONS: Option[] = [
  { value: 'disliked', label: 'No me gusta' },
  { value: 'no_equipment', label: 'No tengo material' },
  { value: 'injury', label: 'Molestia o lesión' },
  { value: 'no_time', label: 'Falta de tiempo' },
  { value: 'other', label: 'Otro' },
];

export const MEAL_REASONS: Option[] = [
  { value: 'disliked', label: 'No me gusta' },
  { value: 'missing_ingredients', label: 'Sin ingredientes' },
  { value: 'no_time', label: 'Falta de tiempo' },
  { value: 'other', label: 'Otro' },
];
