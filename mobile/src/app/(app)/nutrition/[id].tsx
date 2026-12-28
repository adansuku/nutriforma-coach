import { useCallback, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useFocusEffect, useLocalSearchParams, useRouter } from 'expo-router';
import { errorMessage } from '@/api/client';
import * as completionsApi from '@/api/completions';
import * as plansApi from '@/api/plans';
import * as recipesApi from '@/api/recipes';
import * as substitutionsApi from '@/api/substitutions';
import { Card } from '@/components/ui/card';
import { CheckButton } from '@/components/ui/check-button';
import { EmptyState } from '@/components/ui/empty-state';
import { ErrorState } from '@/components/ui/error-state';
import { InlineNotice } from '@/components/ui/inline-notice';
import { PhotoCard } from '@/components/ui/photo-card';
import { ProgressRing } from '@/components/ui/progress-ring';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Tag } from '@/components/ui/tag';
import { TextButton } from '@/components/ui/text-button';
import { Spacing, TouchTarget, Type } from '@/constants/theme';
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
import { useTweenedValue } from '@/features/hoy/use-tweened-value';
import { DaySelector } from '@/features/nutrition/day-selector';
import { MacroRows } from '@/features/nutrition/macro-rows';
import { displayTags, mealAlternatives, RECIPE_PHOTO_HEIGHT } from '@/features/nutrition/recipe-tags';
import { NutritionSkeleton } from '@/features/nutrition/skeletons';
import { takeChange } from '@/features/plan/change-notice';
import { CoachTag } from '@/features/plan/coach-tag';
import { isDone, withDayIntake, withMealState } from '@/features/plan/completion';
import { tagLabel } from '@/features/plan/labels';
import { MEAL_REASONS } from '@/features/plan/substitution-reasons';
import { Alternative, SubstitutionSheet } from '@/features/plan/substitution-sheet';
import { useInFlight } from '@/features/plan/use-in-flight';
import { useColors } from '@/hooks/use-colors';
import { useResource } from '@/hooks/use-resource';
import { t } from '@/i18n';

type Meal = plansApi.PlannedMeal;

// Keeps a number and its unit on one line when the text wraps (B40).
const NBSP = '\u00a0';
type MacroField = 'protein' | 'carbs' | 'fat';

const MACROS: { field: MacroField; label: 'nutrition.protein' | 'nutrition.carbs' | 'nutrition.fat' }[] = [
  { field: 'protein', label: 'nutrition.protein' },
  { field: 'carbs', label: 'nutrition.carbs' },
  { field: 'fat', label: 'nutrition.fat' },
];

export default function NutritionDetail() {
  const c = useColors();
  const router = useRouter();
  const { id, day: dayParam } = useLocalSearchParams<{ id: string; day?: string }>();

  // This route lives in the `(app)` Tabs and stays mounted after the first
  // visit: it refetches on every focus, so a new plan, a new meal schedule or a
  // day change (midnight) shows up without remounting. A 404 is "this plan no
  // longer exists"; any other failure is an error with Reintentar (B38).
  const resource = useResource(() => plansApi.getNutritionPlan(String(id)), [id], {
    onFocus: true,
    notFoundAsEmpty: true,
  });
  const plan = resource.data;
  const setPlan = resource.setData;

  const [sheetOpen, setSheetOpen] = useState(false);
  const [active, setActive] = useState<Meal | null>(null);
  const [alternatives, setAlternatives] = useState<Alternative[] | null>(null);
  // Meal whose alternatives could not be loaded, and why; its card offers Reintentar.
  const [alternativesFailure, setAlternativesFailure] = useState<{ mealId: string; message: string } | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // Meal whose last toggle failed; its card shows the message.
  const [failedMealId, setFailedMealId] = useState<string | null>(null);
  const { busy: inFlight, start, finish } = useInFlight();
  // Plan day picked in the selector; until the user picks one, today's (or
  // day 1 outside the plan week), as the backend reports it. Reset on every
  // focus, so the detail always reopens on today.
  const [pickedDay, setPickedDay] = useState<number | null>(null);
  // A substitution just went through, here or in the recipe detail (B37).
  const [changed, setChanged] = useState(false);

  useFocusEffect(
    useCallback(() => {
      setChanged(takeChange('meal'));
    }, []),
  );

  useFocusEffect(
    useCallback(() => {
      // A message anchored to a meal opens its plan day (NUTRI-060).
      const requested = Number(dayParam);
      setPickedDay(Number.isInteger(requested) && requested >= 1 && requested <= 7 ? requested : null);
    }, [dayParam]),
  );

  const day = pickedDay ?? defaultDay(plan);
  const meals = mealsForDay(plan, day);
  // Consumed vs target comes from the backend (`intake_by_day`, then each
  // toggle's `intake`). Older payloads without it keep the planned totals.
  const intake = intakeForDay(plan, day);
  const plannedMacro = (field: MacroField) => meals.reduce((total, meal) => total + meal.recipe[field], 0);
  const kcal = intake ? intake.consumed.kcal : plannedKcal(meals);
  const targetKcal = intake ? intake.target.kcal : (plan?.target_kcal ?? 0);
  const macro = (field: MacroField) => (intake ? intake.consumed[field] : plannedMacro(field));
  const macroTarget = (field: MacroField) => (intake ? intake.target[field] : (plan?.[field] ?? 0));
  // The ring fills smoothly as meals are marked (none under Reduce Motion).
  const fill = useTweenedValue(targetKcal > 0 ? kcal / targetKcal : 0);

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
      setPlan(
        (value) =>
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

  // A failed catalog load is not «no alternatives»: the sheet closes and the
  // meal says so, with Reintentar.
  const openChange = async (meal: Meal) => {
    setChanged(false);
    setActive(meal);
    setSheetOpen(true);
    setAlternatives(null);
    setAlternativesFailure(null);
    setError(null);
    try {
      const list = await recipesApi.listRecipes();
      setAlternatives(mealAlternatives(list, meal.recipe.id, meal.type));
    } catch (e) {
      setSheetOpen(false);
      setAlternativesFailure({ mealId: meal.id, message: errorMessage(e) });
    }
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
      await resource.reload();
      setSheetOpen(false);
      setActive(null);
      setChanged(true);
    } catch (e) {
      // A locked meal answers 422 with the reason, already translated; no
      // connection or a server failure says what to do.
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  };

  const openRecipe = (meal: Meal, servings: number, locked: boolean) => {
    // Back from the recipe returns to this day, not to today.
    router.setParams({ day: String(day) });
    router.push({
      pathname: '/(app)/recipe/[id]',
      params: {
        id: meal.recipe.id,
        mealId: meal.id,
        mealType: meal.type,
        servings: String(servings),
        allowChange: String(!locked),
      },
    });
  };

  const content = () => {
    if (resource.status === 'loading') return <NutritionSkeleton />;
    if (resource.status === 'error') {
      return <ErrorState kind={resource.kind} onRetry={resource.reload} />;
    }
    if (!plan) {
      return (
        <EmptyState
          icon="restaurant-outline"
          title={t('nutrition.missingTitle')}
          message={t('nutrition.missingBody')}
          actionLabel={t('nutrition.backToToday')}
          onAction={() => router.replace('/(app)/plan')}
        />
      );
    }

    return (
      <>
        <DaySelector days={planDays(plan)} selected={day} today={planToday(plan)} onSelect={setPickedDay} />

        <View style={styles.summary}>
          <ProgressRing
            value={fill}
            size={120}
            label={formatNumber(kcal)}
            sublabel={t('hoy.caloriesTarget', { target: formatNumber(targetKcal) })}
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

        <MacroRows
          items={MACROS.map(({ field, label }) => {
            const value = formatNumber(macro(field));
            const target = formatNumber(macroTarget(field));
            return {
              label: t(label),
              value: t('nutrition.macroOf', { value, target }),
              accessibleValue: t('nutrition.macroOfSpoken', { value, target }),
              progress: macroTarget(field) > 0 ? macro(field) / macroTarget(field) : 0,
            };
          })}
        />

        {changed ? <InlineNotice tone="success" message={t('substitution.mealChanged')} /> : null}

        {/* Remounts per day so the new day's meals fade in (none under Reduce Motion). */}
        <Reveal key={day} style={styles.meals}>
          {meals.length === 0 ? (
            <Text style={[styles.body, { color: c.inkMuted }]}>{t('nutrition.dayEmpty')}</Text>
          ) : null}

          {meals.map((meal) => (
            <MealCard
              key={meal.id}
              meal={meal}
              busy={inFlight.has(meal.id)}
              toggleFailed={failedMealId === meal.id}
              alternativesError={alternativesFailure?.mealId === meal.id ? alternativesFailure.message : null}
              onToggle={() => toggleMeal(meal, !isDone(meal))}
              onOpenRecipe={openRecipe}
              onChange={() => openChange(meal)}
            />
          ))}
        </Reveal>
      </>
    );
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('nutrition.title')} fallback="/(app)/plan" />
      <ScrollView contentContainerStyle={styles.container}>{content()}</ScrollView>

      <SubstitutionSheet
        key={active?.id ?? 'closed'}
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

type MealCardProps = {
  meal: Meal;
  busy: boolean;
  toggleFailed: boolean;
  /** Why the «Cambiar» alternatives did not load, or null. */
  alternativesError: string | null;
  onToggle: () => void;
  onOpenRecipe: (meal: Meal, servings: number, locked: boolean) => void;
  onChange: () => void;
};

// One meal: photo with its slot, what it brings, the recipe and change links
// and, on the right, the done check — the same place as in the training
// screen (B39). Labels that only inform are Tags, never Chips (B41).
function MealCard({ meal, busy, toggleFailed, alternativesError, onToggle, onOpenRecipe, onChange }: MealCardProps) {
  const c = useColors();
  const servings = Number(meal.servings ?? 1);
  const notes = meal.notes?.trim();
  const locked = meal.allow_substitutions === false;
  const done = isDone(meal);
  const tags = displayTags(meal.recipe.tags);

  return (
    <View style={styles.meal}>
      <PhotoCard
        imageUrl={meal.recipe.image_url}
        kind="recipe"
        title={meal.recipe.name}
        chipLabel={mealHeading(meal)}
        height={RECIPE_PHOTO_HEIGHT}
      />
      {meal.origin === 'coach' ? <CoachTag /> : null}
      <View style={styles.mealRow}>
        <View style={styles.mealBody}>
          <Text style={[styles.muted, { color: c.inkMuted }]}>
            {done ? `${t('nutrition.mealDone')} · ` : ''}
            {`${formatNumber(mealKcal(meal))}${NBSP}${t('common.kcal')}`} ·{' '}
            {servings === 1
              ? t('nutrition.proteinAmount', { grams: formatNumber(meal.recipe.protein) })
              : t('nutrition.servings', { count: String(servings).replace('.', ',') })}
          </Text>
          <View style={styles.links}>
            <Pressable
              onPress={() => onOpenRecipe(meal, servings, locked)}
              accessibilityRole="link"
              accessibilityLabel={`${t('nutrition.viewRecipe')}: ${meal.recipe.name}`}
              style={styles.linkTarget}
            >
              <Text style={[styles.link, { color: c.greenText }]}>{t('nutrition.viewRecipe')}</Text>
            </Pressable>
            {locked ? null : (
              // Named after its meal: every row has a «Cambiar» (B40).
              <TextButton
                label={t('common.change')}
                accessibilityLabel={t('nutrition.changeMeal', { name: meal.recipe.name })}
                onPress={onChange}
              />
            )}
          </View>
        </View>
        <CheckButton checked={done} label={`${mealHeading(meal)}: ${meal.recipe.name}`} busy={busy} onPress={onToggle} />
      </View>
      {tags.length > 0 ? (
        <View style={styles.tags}>
          {tags.map((tag) => (
            <Tag key={tag} label={tagLabel(tag)} />
          ))}
        </View>
      ) : null}
      {locked ? <Text style={[styles.muted, { color: c.inkMuted }]}>{t('nutrition.locked')}</Text> : null}
      {notes ? (
        <Card title={meal.origin === 'coach' ? t('plan.coachNotes') : t('training.notes')}>
          <Text style={[styles.body, { color: c.inkMuted }]}>{notes}</Text>
        </Card>
      ) : null}
      {toggleFailed ? <InlineNotice tone="danger" message={t('common.completionError')} /> : null}
      {alternativesError ? (
        <View style={styles.notice}>
          <InlineNotice tone="danger" title={t('nutrition.alternativesError')} message={alternativesError} />
          <TextButton label={t('common.retry')} onPress={onChange} />
        </View>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: {
    paddingHorizontal: Spacing.screen,
    paddingTop: Spacing.three,
    paddingBottom: Spacing.five,
    gap: Spacing.three,
  },
  summary: { alignItems: 'center', gap: Spacing.one },
  muted: Type.secondary,
  body: Type.body,
  meals: { gap: Spacing.four },
  meal: { gap: Spacing.two },
  mealRow: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two },
  mealBody: { flex: 1 },
  links: { flexDirection: 'row', flexWrap: 'wrap', columnGap: Spacing.three },
  link: Type.secondaryStrong,
  linkTarget: { minHeight: TouchTarget, justifyContent: 'center' },
  tags: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.one },
  notice: { gap: Spacing.one },
});
