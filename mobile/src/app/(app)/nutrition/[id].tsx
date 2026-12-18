import { useCallback, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useFocusEffect, useLocalSearchParams, useRouter } from 'expo-router';
import { ApiError } from '@/api/client';
import * as completionsApi from '@/api/completions';
import * as plansApi from '@/api/plans';
import * as recipesApi from '@/api/recipes';
import * as substitutionsApi from '@/api/substitutions';
import { CheckButton } from '@/components/ui/check-button';
import { Card } from '@/components/ui/card';
import { Chip } from '@/components/ui/chip';
import { PhotoCard } from '@/components/ui/photo-card';
import { ProgressBar } from '@/components/ui/progress-bar';
import { ProgressRing } from '@/components/ui/progress-ring';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Spacing, Type } from '@/constants/theme';
import {
  defaultDay,
  formatNumber,
  intakeForDay,
  mealHeading,
  mealKcal,
  mealsForDay,
  planDays,
  plannedKcal,
  planToday,
} from '@/features/hoy/hoy';
import { DaySelector } from '@/features/nutrition/day-selector';
import { CoachTag } from '@/features/plan/coach-tag';
import { isDone, withDayIntake, withMealState } from '@/features/plan/completion';
import { useInFlight } from '@/features/plan/use-in-flight';
import { tagLabel } from '@/features/plan/labels';
import { MEAL_REASONS } from '@/features/plan/substitution-reasons';
import { Alternative, SubstitutionSheet } from '@/features/plan/substitution-sheet';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

type Meal = plansApi.PlannedMeal;
type MacroField = 'protein' | 'carbs' | 'fat';

export default function NutritionDetail() {
  const c = useColors();
  const router = useRouter();
  const { id, day: dayParam } = useLocalSearchParams<{ id: string; day?: string }>();

  const [plan, setPlan] = useState<plansApi.NutritionPlan | null | undefined>(undefined);
  const [sheetOpen, setSheetOpen] = useState(false);
  const [active, setActive] = useState<Meal | null>(null);
  const [alternatives, setAlternatives] = useState<Alternative[] | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // Meal whose last toggle failed; its card shows the message.
  const [failedMealId, setFailedMealId] = useState<string | null>(null);
  const { busy: inFlight, start, finish } = useInFlight();
  // Plan day picked in the selector; until the user picks one, today's (or
  // day 1 outside the plan week), as the backend reports it. Cleared on every
  // focus, so the detail always reopens on today.
  const [pickedDay, setPickedDay] = useState<number | null>(null);

  const load = useCallback(async () => {
    const data = await plansApi.getNutritionPlan(String(id)).catch(() => null);
    setPlan(data);
  }, [id]);

  // This route lives in the `(app)` Tabs and stays mounted after the first
  // visit: on every focus drop the picked day and refetch, so a new plan, a
  // new meal schedule or a day change (midnight) shows up without remounting.
  useFocusEffect(
    useCallback(() => {
      // A message anchored to a meal opens its plan day (NUTRI-060).
      const requested = Number(dayParam);
      setPickedDay(Number.isInteger(requested) && requested >= 1 && requested <= 7 ? requested : null);
      load();
    }, [load, dayParam]),
  );

  const day = pickedDay ?? defaultDay(plan ?? null);
  const meals = mealsForDay(plan ?? null, day);
  // Consumed vs target comes from the backend (`intake_by_day`, then each
  // toggle's `intake`). Older payloads without it keep the planned totals.
  const intake = intakeForDay(plan ?? null, day);
  const plannedMacro = (field: MacroField) => meals.reduce((total, meal) => total + meal.recipe[field], 0);
  const kcal = intake ? intake.consumed.kcal : plannedKcal(meals);
  const targetKcal = intake ? intake.target.kcal : (plan?.target_kcal ?? 0);
  const macro = (field: MacroField) => (intake ? intake.consumed[field] : plannedMacro(field));
  const macroTarget = (field: MacroField) => (intake ? intake.target[field] : (plan?.[field] ?? 0));

  // Optimistic: the check flips at once; the API answer brings the state and
  // the day's intake. On failure only this meal rolls back.
  const toggleMeal = async (meal: Meal, next: boolean) => {
    if (!start(meal.id)) return;
    const previous = { completed: isDone(meal), completed_at: meal.completed_at ?? null };
    setFailedMealId(null);
    setPlan((value) => value && withMealState(value, meal.id, { completed: next, completed_at: null }));
    try {
      const result = next
        ? await completionsApi.completeMeal(meal.id)
        : await completionsApi.uncompleteMeal(meal.id);
      setPlan((value) =>
        value &&
        withDayIntake(
          withMealState(value, meal.id, { completed: result.completed, completed_at: result.completed_at }),
          result.intake,
        ),
      );
    } catch {
      setPlan((value) => value && withMealState(value, meal.id, previous));
      setFailedMealId(meal.id);
    } finally {
      finish(meal.id);
    }
  };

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
    } catch (e) {
      // A locked meal answers 422 with the reason, already translated.
      setError(e instanceof ApiError && e.status === 422 ? e.message : t('common.changeError'));
    } finally {
      setBusy(false);
    }
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('nutrition.title')} fallback="/(app)/plan" />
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
          <DaySelector days={planDays(plan)} selected={day} today={planToday(plan)} onSelect={setPickedDay} />

          <View style={styles.summary}>
            <ProgressRing
              value={targetKcal > 0 ? kcal / targetKcal : 0}
              size={120}
              label={t('hoy.caloriesValue', {
                value: formatNumber(kcal),
                target: formatNumber(targetKcal),
              })}
              accessibilityLabel={
                intake
                  ? t('nutrition.kcalOf', { value: formatNumber(kcal), target: formatNumber(targetKcal) })
                  : undefined
              }
            />
            <Text style={[styles.muted, { color: c.inkMuted }]}>
              {intake ? t('hoy.caloriesConsumed') : t('hoy.caloriesPlanned')} · {t('common.kcal')}
            </Text>
          </View>

          {[
            { label: t('nutrition.protein'), value: macro('protein'), target: macroTarget('protein') },
            { label: t('nutrition.carbs'), value: macro('carbs'), target: macroTarget('carbs') },
            { label: t('nutrition.fat'), value: macro('fat'), target: macroTarget('fat') },
          ].map((item) => (
            <View key={item.label} style={styles.bar}>
              <Text style={[styles.barLabel, { color: c.ink }]}>
                {item.label} · {formatNumber(item.value)} / {formatNumber(item.target)}{' '}
                {t('nutrition.grams')}
              </Text>
              <ProgressBar value={item.target > 0 ? item.value / item.target : 0} />
            </View>
          ))}

          {/* Remounts per day so the new day's meals fade in (none under Reduce Motion). */}
          <Reveal key={day} style={styles.meals}>
            {meals.length === 0 ? (
              <Text style={[styles.body, { color: c.inkMuted }]}>{t('nutrition.dayEmpty')}</Text>
            ) : null}

            {meals.map((meal) => {
              const servings = Number(meal.servings ?? 1);
              const notes = meal.notes?.trim();
              const locked = meal.allow_substitutions === false;

              return (
              <View key={meal.id} style={styles.meal}>
                <PhotoCard
                  imageUrl={meal.recipe.image_url}
                  title={meal.recipe.name}
                  chipLabel={mealHeading(meal)}
                  height={180}
                />
                {meal.origin === 'coach' ? <CoachTag /> : null}
                <View style={styles.mealRow}>
                  <CheckButton
                    checked={isDone(meal)}
                    label={`${mealHeading(meal)}: ${meal.recipe.name}`}
                    busy={inFlight.has(meal.id)}
                    onPress={() => toggleMeal(meal, !isDone(meal))}
                  />
                  <Text style={[styles.muted, styles.mealMeta, { color: c.inkMuted }]}>
                    {isDone(meal) ? `${t('nutrition.mealDone')} · ` : ''}
                    {formatNumber(mealKcal(meal))} {t('common.kcal')} ·{' '}
                    {servings === 1
                      ? t('nutrition.proteinAmount', { grams: formatNumber(meal.recipe.protein) })
                      : t('nutrition.servings', { count: String(servings).replace('.', ',') })}
                  </Text>
                  <Pressable
                    onPress={() => {
                      // Back from the recipe returns to this day, not to today.
                      router.setParams({ day: String(day) });
                      router.push({
                        pathname: '/(app)/recipe/[id]',
                        params: {
                          id: meal.recipe.id,
                          mealId: meal.id,
                          servings: String(servings),
                          allowChange: String(!locked),
                        },
                      });
                    }}
                    accessibilityRole="link"
                    accessibilityLabel={`${t('nutrition.viewRecipe')}: ${meal.recipe.name}`}
                    style={styles.linkTarget}
                  >
                    <Text style={[styles.link, { color: c.greenText }]}>{t('nutrition.viewRecipe')}</Text>
                  </Pressable>
                  {locked ? null : (
                    <Pressable onPress={() => openChange(meal)} accessibilityRole="button" style={styles.linkTarget}>
                      <Text style={[styles.link, { color: c.greenText }]}>{t('common.change')}</Text>
                    </Pressable>
                  )}
                </View>
                {locked ? (
                  <Text style={[styles.muted, { color: c.inkMuted }]}>{t('nutrition.locked')}</Text>
                ) : null}
                {notes ? (
                  <Card title={meal.origin === 'coach' ? t('plan.coachNotes') : t('training.notes')}>
                    <Text style={[styles.body, { color: c.inkMuted }]}>{notes}</Text>
                  </Card>
                ) : null}
                {failedMealId === meal.id ? (
                  <Text
                    style={[styles.error, { color: c.danger }]}
                    accessibilityRole="alert"
                    accessibilityLiveRegion="polite"
                  >
                    {t('common.completionError')}
                  </Text>
                ) : null}
                {meal.recipe.tags.length > 0 && (
                  <View style={styles.tags}>
                    {meal.recipe.tags.map((tag) => (
                      <Chip key={tag} label={tagLabel(tag)} />
                    ))}
                  </View>
                )}
              </View>
              );
            })}
          </Reveal>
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
  meals: { gap: Spacing.three },
  meal: { gap: Spacing.one, marginTop: Spacing.two },
  mealRow: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two },
  mealMeta: { flex: 1 },
  link: Type.secondaryStrong,
  linkTarget: { minHeight: 48, justifyContent: 'center' },
  error: Type.secondaryStrong,
  tags: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.one },
});
