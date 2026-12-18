import { t, type Key } from '@/i18n';

const INTENSITY: Key[] = ['intensity.easy', 'intensity.medium', 'intensity.high'];

/** RPE 1–10 in words: 1–4 suave, 5–7 moderada, 8–10 alta. */
export function intensityLabel(rpe: number | null): string {
  if (rpe === null || !Number.isFinite(rpe)) return t('common.unknown');
  if (rpe <= 4) return t(INTENSITY[0]);
  if (rpe <= 7) return t(INTENSITY[1]);

  return t(INTENSITY[2]);
}

export function equipmentLabel(equipment: string | null): string {
  if (!equipment) return t('common.unknown');
  if (equipment === 'gym') return t('equipment.gym');
  if (equipment === 'home') return t('equipment.home');

  return t('equipment.other');
}

const TAGS: Record<string, Key> = {
  vegetarian: 'tag.vegetarian',
  vegan: 'tag.vegan',
  gluten_free: 'tag.gluten_free',
  lactose_free: 'tag.lactose_free',
  fermented: 'tag.fermented',
  prebiotic: 'tag.prebiotic',
  high_fiber: 'tag.high_fiber',
  plant_diversity: 'tag.plant_diversity',
  polyphenols: 'tag.polyphenols',
  breakfast: 'meal.breakfast',
  lunch: 'meal.lunch',
  dinner: 'meal.dinner',
  snack: 'meal.snack',
};

/** Known diet, meal and microbiota tags in Spanish; unknown codes stay as the backend sends them. */
export function tagLabel(tag: string): string {
  const key = TAGS[tag];

  return key ? t(key) : tag;
}

const MUSCLES: Record<string, Key> = {
  legs: 'muscle.legs',
  chest: 'muscle.chest',
  back: 'muscle.back',
  shoulders: 'muscle.shoulders',
  arms: 'muscle.arms',
  core: 'muscle.core',
  full_body: 'muscle.full_body',
};

/** Known muscle groups in Spanish; free-text values stay as typed. */
export function muscleLabel(group: string): string {
  const key = MUSCLES[group];

  return key ? t(key) : group;
}

// «1. », «2) » or «- » typed (or written by the AI) at the start of a step.
const STEP_MARKER = /^(?:\d{1,2}[.)]\s+|[-•*]\s+)/;

/**
 * Steps of a method: one per line, blank lines skipped. The app numbers them,
 * so a marker already in the text is dropped.
 */
export function instructionSteps(text: string | null | undefined): string[] {
  return (text ?? '')
    .split(/\r?\n/)
    .map((line) => line.trim().replace(STEP_MARKER, ''))
    .filter(Boolean);
}
