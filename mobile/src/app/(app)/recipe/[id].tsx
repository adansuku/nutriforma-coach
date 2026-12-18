import { useCallback, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useFocusEffect, useLocalSearchParams } from 'expo-router';
import { ApiError } from '@/api/client';
import * as recipesApi from '@/api/recipes';
import * as substitutionsApi from '@/api/substitutions';
import { Button } from '@/components/ui/button';
import { Chip } from '@/components/ui/chip';
import { PhotoCard } from '@/components/ui/photo-card';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Spacing, Type } from '@/constants/theme';
import { formatNumber } from '@/features/hoy/hoy';
import { instructionSteps, tagLabel } from '@/features/plan/labels';
import { MEAL_REASONS } from '@/features/plan/substitution-reasons';
import { Alternative, SubstitutionSheet } from '@/features/plan/substitution-sheet';
import { StepsList } from '@/features/plan/steps-list';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useGoBack } from '@/hooks/use-go-back';

// Grams of an ingredient for the servings the athlete eats; the recipe stores
// quantities for `base` servings.
function scaledGrams(quantity: number, servings: number, base: number): number {
  return Math.round((quantity * servings) / (base > 0 ? base : 1));
}

type Params = {
  id: string;
  mealId?: string;
  servings?: string;
  allowChange?: string;
};

// The route stays mounted in the Tabs: opening another recipe only changes the
// params, so the key starts it clean instead of showing the previous one.
export default function RecipeDetail() {
  const params = useLocalSearchParams<Params>();

  return <RecipeContent key={`${params.id}:${params.mealId ?? ''}`} {...params} />;
}

function RecipeContent({ id, mealId, servings: servingsParam, allowChange }: Params) {
  const c = useColors();
  const goBack = useGoBack('/(app)/plan');

  const [recipe, setRecipe] = useState<recipesApi.RecipeDetail | null | undefined>(undefined);
  const [sheetOpen, setSheetOpen] = useState(false);
  const [alternatives, setAlternatives] = useState<Alternative[] | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // On every focus, so a failed load is retried when the screen is reopened.
  useFocusEffect(
    useCallback(() => {
      let cancelled = false;
      recipesApi
        .getRecipe(String(id))
        .catch(() => null)
        .then((data) => {
          if (!cancelled) setRecipe((current) => data ?? current ?? null);
        });

      return () => {
        cancelled = true;
      };
    }, [id]),
  );

  const parsed = Number(servingsParam);
  const servings = Number.isFinite(parsed) && parsed > 0 ? parsed : 1;
  const base = Number(recipe?.base_servings ?? 1);
  const steps = instructionSteps(recipe?.instructions);
  const canChange = Boolean(mealId) && allowChange === 'true';

  const openChange = useCallback(async () => {
    setSheetOpen(true);
    setAlternatives(null);
    setError(null);
    const list = await recipesApi.listRecipes().catch(() => []);
    setAlternatives(
      list
        .filter((item) => item.id !== String(id))
        .map((item) => ({
          id: item.id,
          title: item.name,
          subtitle: `${formatNumber(item.kcal)} ${t('common.kcal')}`,
          imageUrl: item.image_url,
        })),
    );
  }, [id]);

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
      goBack();
    } catch (e) {
      // A locked meal answers 422 with the reason, already translated.
      setError(e instanceof ApiError && e.status === 422 ? e.message : t('common.changeError'));
    } finally {
      setBusy(false);
    }
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('recipe.title')} fallback="/(app)/plan" />
      {recipe === undefined ? (
        <View style={styles.center}>
          <ActivityIndicator color={c.green} />
        </View>
      ) : !recipe ? (
        <View style={styles.container}>
          <Text style={[styles.body, { color: c.inkMuted }]}>{t('recipe.notFound')}</Text>
        </View>
      ) : (
        <ScrollView contentContainerStyle={styles.container}>
          <Reveal style={styles.stack}>
            <PhotoCard imageUrl={recipe.image_url} title={recipe.name} height={200} />

            <View style={styles.row}>
              <Chip label={servings === 1 ? t('recipe.oneServing') : t('recipe.servings', { count: String(servings).replace('.', ',') })} selected />
            </View>
            <Text style={[styles.macros, { color: c.ink }]}>
              <Text style={{ color: c.inkMuted }}>{t('recipe.perServing')}: </Text>
              {formatNumber(recipe.kcal)} {t('common.kcal')} · {t('nutrition.protein')}{' '}
              {t('recipe.grams', { grams: formatNumber(recipe.protein) })} · {t('nutrition.carbs')}{' '}
              {t('recipe.grams', { grams: formatNumber(recipe.carbs) })} · {t('nutrition.fat')}{' '}
              {t('recipe.grams', { grams: formatNumber(recipe.fat) })}
            </Text>

            {recipe.tags.length > 0 ? (
              <View style={styles.tags}>
                {recipe.tags.map((tag) => (
                  <Chip key={tag} label={tagLabel(tag)} />
                ))}
              </View>
            ) : null}

            {canChange ? <Button label={t('common.change')} variant="tertiary" onPress={openChange} /> : null}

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
        </ScrollView>
      )}

      <SubstitutionSheet
        visible={sheetOpen}
        title={t('change.mealTitle')}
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
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  container: { padding: Spacing.three, paddingBottom: Spacing.five },
  stack: { gap: Spacing.three },
  row: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two },
  body: Type.body,
  bodyStrong: Type.bodyStrong,
  macros: Type.secondaryStrong,
  heading: Type.subtitle,
  tags: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.one },
  ingredient: { flexDirection: 'row', justifyContent: 'space-between', gap: Spacing.two, minHeight: 32 },
  ingredientName: { flex: 1 },
});
