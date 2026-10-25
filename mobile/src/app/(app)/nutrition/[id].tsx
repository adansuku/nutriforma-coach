import { useCallback, useEffect, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useLocalSearchParams } from 'expo-router';
import * as plansApi from '@/api/plans';
import * as recipesApi from '@/api/recipes';
import * as substitutionsApi from '@/api/substitutions';
import { Chip } from '@/components/ui/chip';
import { PhotoCard } from '@/components/ui/photo-card';
import { ProgressBar } from '@/components/ui/progress-bar';
import { ProgressRing } from '@/components/ui/progress-ring';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Spacing, Type } from '@/constants/theme';
import { formatNumber, mealLabel, mealsForToday, planDayIndex, plannedKcal } from '@/features/hoy/hoy';
import { tagLabel } from '@/features/plan/labels';
import { MEAL_REASONS } from '@/features/plan/substitution-reasons';
import { Alternative, SubstitutionSheet } from '@/features/plan/substitution-sheet';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

type Meal = plansApi.NutritionPlan['meals'][number];

export default function NutritionDetail() {
  const c = useColors();
  const { id } = useLocalSearchParams<{ id: string }>();

  const [plan, setPlan] = useState<plansApi.NutritionPlan | null | undefined>(undefined);
  const [sheetOpen, setSheetOpen] = useState(false);
  const [active, setActive] = useState<Meal | null>(null);
  const [alternatives, setAlternatives] = useState<Alternative[] | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    const data = await plansApi.getNutritionPlan(String(id)).catch(() => null);
    setPlan(data);
  }, [id]);

  // eslint-disable-next-line react-hooks/set-state-in-effect
  useEffect(() => { load(); }, [load]);

  const meals = plan ? mealsForToday(plan, planDayIndex(plan.starts_on, new Date())) : [];
  const kcal = plannedKcal(meals);
  const macro = (field: 'protein' | 'carbs' | 'fat') =>
    meals.reduce((total, meal) => total + meal.recipe[field], 0);

  const openChange = async (meal: Meal) => {
    setActive(meal);
    setSheetOpen(true);
    setAlternatives(null);
    setError(null);
    const list = await recipesApi.listRecipes().catch(() => []);
    setAlternatives(
      list
        .filter((item) => item.id !== meal.recipe.id)
        .map((item) => ({
          id: item.id,
          title: item.name,
          subtitle: `${formatNumber(item.kcal)} ${t('common.kcal')}`,
          imageUrl: item.image_url,
        })),
    );
  };

  const confirm = async (recipeId: string, reason: string | null) => {
    if (!active) return;
    setBusy(true);
    setError(null);
    try {
      await substitutionsApi.substituteMeal(active.id, {
        recipe_id: recipeId,
        reason: (reason as substitutionsApi.SubstitutionReason) || undefined,
      });
      await load();
      setSheetOpen(false);
      setActive(null);
    } catch {
      setError(t('common.changeError'));
    } finally {
      setBusy(false);
    }
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('nutrition.title')} />
      {plan === undefined ? (
        <View style={styles.center}>
          <ActivityIndicator color={c.green} />
        </View>
      ) : !plan ? (
        <View style={styles.container}>
          <Text style={[styles.body, { color: c.inkMuted }]}>{t('nutrition.notFound')}</Text>
        </View>
      ) : (
        <ScrollView contentContainerStyle={styles.container}>
          <View style={styles.summary}>
            <ProgressRing
              value={plan.target_kcal > 0 ? kcal / plan.target_kcal : 0}
              size={120}
              label={t('hoy.caloriesValue', {
                value: formatNumber(kcal),
                target: formatNumber(plan.target_kcal),
              })}
            />
            <Text style={[styles.muted, { color: c.inkMuted }]}>
              {t('hoy.caloriesPlanned')} · {t('common.kcal')}
            </Text>
          </View>

          {[
            { label: t('nutrition.protein'), value: macro('protein'), target: plan.protein },
            { label: t('nutrition.carbs'), value: macro('carbs'), target: plan.carbs },
            { label: t('nutrition.fat'), value: macro('fat'), target: plan.fat },
          ].map((item) => (
            <View key={item.label} style={styles.bar}>
              <Text style={[styles.barLabel, { color: c.ink }]}>
                {item.label} · {formatNumber(item.value)} / {formatNumber(item.target)}{' '}
                {t('nutrition.grams')}
              </Text>
              <ProgressBar value={item.target > 0 ? item.value / item.target : 0} />
            </View>
          ))}

          {meals.map((meal) => (
            <View key={meal.id} style={styles.meal}>
              <PhotoCard
                imageUrl={meal.recipe.image_url}
                title={meal.recipe.name}
                chipLabel={mealLabel(meal.type)}
                height={180}
              />
              <View style={styles.mealRow}>
                <Text style={[styles.muted, { color: c.inkMuted }]}>
                  {formatNumber(meal.recipe.kcal)} {t('common.kcal')} ·{' '}
                  {t('nutrition.proteinAmount', { grams: formatNumber(meal.recipe.protein) })}
                </Text>
                <Pressable onPress={() => openChange(meal)} accessibilityRole="button">
                  <Text style={[styles.link, { color: c.greenText }]}>{t('common.change')}</Text>
                </Pressable>
              </View>
              {meal.recipe.tags.length > 0 && (
                <View style={styles.tags}>
                  {meal.recipe.tags.map((tag) => (
                    <Chip key={tag} label={tagLabel(tag)} />
                  ))}
                </View>
              )}
            </View>
          ))}
        </ScrollView>
      )}

      <SubstitutionSheet
        key={active?.id ?? 'closed'}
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
  container: { padding: Spacing.three, gap: Spacing.three, paddingBottom: Spacing.five },
  summary: { alignItems: 'center', gap: Spacing.one },
  muted: Type.secondary,
  body: Type.body,
  bar: { gap: Spacing.half },
  barLabel: Type.secondaryStrong,
  meal: { gap: Spacing.one, marginTop: Spacing.two },
  mealRow: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' },
  link: Type.secondaryStrong,
  tags: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.one },
});
