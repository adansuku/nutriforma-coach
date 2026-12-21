import type { Recipe } from '@/api/recipes';
import { formatNumber } from '@/features/hoy/hoy';
import type { Alternative } from '@/features/plan/substitution-sheet';
import { t } from '@/i18n';

// Meal-slot tags of the catalog (backend `Recipe::MEAL_TAGS` = `Meal::TYPES`):
// the slots a recipe fits. A recipe with none of them fits any slot.
const SLOT_TAGS = new Set(['breakfast', 'lunch', 'dinner', 'snack']);

/**
 * Tags worth showing on a recipe (diet, microbiota). Slot tags are left out
 * (audit B41): the meal heading already names the slot, and a recipe that also
 * fits «Merienda» would read as a contradiction on a breakfast.
 */
export function displayTags(tags: string[]): string[] {
  return tags.filter((tag) => !SLOT_TAGS.has(tag));
}

/** True when a recipe with these tags fits the meal slot (no slot tag = any slot). */
export function fitsSlot(tags: string[], slot: string | null | undefined): boolean {
  if (!slot || !SLOT_TAGS.has(slot)) return true;
  const slots = tags.filter((tag) => SLOT_TAGS.has(tag));

  return slots.length === 0 || slots.includes(slot);
}

/**
 * «Cambiar comida» alternatives (audit B43): the catalog minus the current
 * recipe, only recipes that fit the meal slot. The backend already drops what
 * the athlete's diet or allergies forbid.
 */
export function mealAlternatives(list: Recipe[], currentId: string, slot: string | null | undefined): Alternative[] {
  return list
    .filter((item) => item.id !== currentId && fitsSlot(item.tags ?? [], slot))
    .map((item) => ({
      id: item.id,
      title: item.name,
      subtitle: `${formatNumber(item.kcal)} ${t('common.kcal')}`,
      imageUrl: item.image_url,
    }));
}

/** Photo height of a recipe in Comidas and in the recipe detail: one aspect ratio everywhere. */
export const RECIPE_PHOTO_HEIGHT = 160;
