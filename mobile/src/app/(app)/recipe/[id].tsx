import { useCallback, useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { useLocalSearchParams } from 'expo-router';
import { errorMessage } from '@/api/client';
import * as recipesApi from '@/api/recipes';
import * as substitutionsApi from '@/api/substitutions';
import { Button } from '@/components/ui/button';
import { EmptyState } from '@/components/ui/empty-state';
import { ErrorState } from '@/components/ui/error-state';
import { InlineNotice } from '@/components/ui/inline-notice';
import { PhotoCard } from '@/components/ui/photo-card';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Tag } from '@/components/ui/tag';
import { TextButton } from '@/components/ui/text-button';
import { Spacing, Type } from '@/constants/theme';
import { formatNumber } from '@/features/hoy/hoy';
import { MacroRows } from '@/features/nutrition/macro-rows';
import { displayTags, mealAlternatives, RECIPE_PHOTO_HEIGHT } from '@/features/nutrition/recipe-tags';
import { RecipeSkeleton } from '@/features/nutrition/skeletons';
import { instructionSteps, tagLabel } from '@/features/plan/labels';
import { StepsList } from '@/features/plan/steps-list';
import { announceChange } from '@/features/plan/change-notice';
import { MEAL_REASONS } from '@/features/plan/substitution-reasons';
import { Alternative, SubstitutionSheet } from '@/features/plan/substitution-sheet';
import { useColors } from '@/hooks/use-colors';
import { useGoBack } from '@/hooks/use-go-back';
import { useResource } from '@/hooks/use-resource';
import { t } from '@/i18n';

// Grams of an ingredient for the servings the athlete eats; the recipe stores
// quantities for `base` servings.
function scaledGrams(quantity: number, servings: number, base: number): number {
  return Math.round((quantity * servings) / (base > 0 ? base : 1));
}

type Params = {
  id: string;
  mealId?: string;
  /** Slot of the meal (`breakfast`…), to offer alternatives that fit it. */
  mealType?: string;
  servings?: string;
  allowChange?: string;
};

// The route stays mounted in the Tabs: opening another recipe only changes the
// params, so the key starts it clean instead of showing the previous one.
export default function RecipeDetail() {
  const params = useLocalSearchParams<Params>();

  return <RecipeContent key={`${params.id}:${params.mealId ?? ''}`} {...params} />;
}

function RecipeContent({ id, mealId, mealType, servings: servingsParam, allowChange }: Params) {
  const c = useColors();
  const goBack = useGoBack('/(app)/plan');

  // Reloaded on every focus; a failed refresh keeps the recipe on screen. A
  // 404 is "no longer available", anything else an error with Reintentar (B47).
  const resource = useResource(() => recipesApi.getRecipe(String(id)), [id], {
    onFocus: true,
    notFoundAsEmpty: true,
  });
  const recipe = resource.data;

  const [sheetOpen, setSheetOpen] = useState(false);
  const [alternatives, setAlternatives] = useState<Alternative[] | null>(null);
  const [alternativesError, setAlternativesError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const parsed = Number(servingsParam);
  const servings = Number.isFinite(parsed) && parsed > 0 ? parsed : 1;
  const canChange = Boolean(mealId) && allowChange === 'true';

  // A failed catalog load is not «no alternatives»: the sheet closes and the
  // screen says so, with Reintentar.
  const openChange = useCallback(async () => {
    setSheetOpen(true);
    setAlternatives(null);
    setAlternativesError(null);
    setError(null);
    try {
      const list = await recipesApi.listRecipes();
      setAlternatives(mealAlternatives(list, String(id), mealType));
    } catch (e) {
      setSheetOpen(false);
      setAlternativesError(errorMessage(e));
    }
  }, [id, mealType]);

  const confirm = async (recipeId: string, reason: string | null) => {
    if (!mealId) return;
    setBusy(true);
    setError(null);
    try {
      await substitutionsApi.substituteMeal(mealId, {
        recipe_id: recipeId,
        reason: (reason as substitutionsApi.SubstitutionReason) || undefined,
      });
      setSheetOpen(false);
      // The meals it returns to say the change is done (B37).
      announceChange('meal');
      goBack();
    } catch (e) {
      // A locked meal answers 422 with the reason, already translated.
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  };

  const content = () => {
    if (resource.status === 'loading') return <RecipeSkeleton />;
    if (resource.status === 'error') return <ErrorState kind={resource.kind} onRetry={resource.reload} />;
    if (!recipe) {
      return <EmptyState icon="restaurant-outline" title={t('recipe.missingTitle')} message={t('recipe.missingBody')} />;
    }

    const base = Number(recipe.base_servings ?? 1);
    const steps = instructionSteps(recipe.instructions);
    const tags = displayTags(recipe.tags);

    return (
      <Reveal style={styles.stack}>
        <PhotoCard imageUrl={recipe.image_url} kind="recipe" title={recipe.name} height={RECIPE_PHOTO_HEIGHT} />

        {/* What the athlete eats and diet labels: information, never a selected control (B45, B41). */}
        <View style={styles.tags}>
          <Tag
            tone="green"
            label={
              servings === 1
                ? t('recipe.oneServing')
                : t('recipe.servings', { count: String(servings).replace('.', ',') })
            }
          />
          {tags.map((tag) => (
            <Tag key={tag} label={tagLabel(tag)} />
          ))}
        </View>

        <View style={styles.section}>
          <Text style={[styles.sectionTitle, { color: c.ink }]} accessibilityRole="header">
            {t('recipe.perServing')}
          </Text>
          <MacroRows
            items={[
              { label: t('recipe.energy'), value: t('recipe.kcal', { kcal: formatNumber(recipe.kcal) }) },
              { label: t('nutrition.protein'), value: t('recipe.grams', { grams: formatNumber(recipe.protein) }) },
              { label: t('nutrition.carbs'), value: t('recipe.grams', { grams: formatNumber(recipe.carbs) }) },
              { label: t('nutrition.fat'), value: t('recipe.grams', { grams: formatNumber(recipe.fat) }) },
            ]}
          />
        </View>

        {canChange ? <Button label={t('common.change')} variant="tertiary" onPress={openChange} /> : null}
        {alternativesError ? (
          <View style={styles.notice}>
            <InlineNotice tone="danger" title={t('nutrition.alternativesError')} message={alternativesError} />
            <TextButton label={t('common.retry')} onPress={openChange} />
          </View>
        ) : null}

        <Text style={[styles.heading, { color: c.ink }]} accessibilityRole="header">
          {t('recipe.ingredients')}
        </Text>
        {recipe.foods.length === 0 ? (
          <Text style={[styles.body, { color: c.inkMuted }]}>{t('recipe.noIngredients')}</Text>
        ) : (
          recipe.foods.map((item, index) => (
            <View key={`${item.food.id}-${index}`} style={styles.ingredient}>
              <Text style={[styles.body, styles.ingredientName, { color: c.ink }]}>
                {item.food.name}
                {item.note ? ` (${item.note})` : ''}
              </Text>
              <Text style={[styles.bodyStrong, { color: c.ink }]}>
                {t('recipe.grams', { grams: formatNumber(scaledGrams(item.quantity_g, servings, base)) })}
              </Text>
            </View>
          ))
        )}

        <Text style={[styles.heading, { color: c.ink }]} accessibilityRole="header">
          {t('recipe.steps')}
        </Text>
        {steps.length === 0 ? (
          <Text style={[styles.body, { color: c.inkMuted }]}>{t('recipe.noInstructions')}</Text>
        ) : (
          <StepsList steps={steps} />
        )}
      </Reveal>
    );
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('recipe.title')} fallback="/(app)/plan" />
      <ScrollView contentContainerStyle={styles.container}>{content()}</ScrollView>

      <SubstitutionSheet
        visible={sheetOpen}
        title={t('change.mealTitle')}
        kind="recipe"
        alternatives={alternatives}
        reasons={MEAL_REASONS}
        busy={busy}
        error={error}
        onClose={() => setSheetOpen(false)}
        onConfirm={confirm}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.three, paddingBottom: Spacing.five },
  stack: { gap: Spacing.three },
  body: Type.body,
  bodyStrong: Type.bodyStrong,
  section: { gap: Spacing.two },
  sectionTitle: Type.bodyStrong,
  heading: Type.subtitle,
  tags: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.one },
  notice: { gap: Spacing.one },
  ingredient: { flexDirection: 'row', justifyContent: 'space-between', gap: Spacing.two, minHeight: Spacing.five },
  ingredientName: { flex: 1 },
});
