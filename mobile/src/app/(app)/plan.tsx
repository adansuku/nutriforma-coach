import { Ionicons } from '@expo/vector-icons';
import { useCallback, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useFocusEffect, useRouter } from 'expo-router';
import * as checkinsApi from '@/api/checkins';
import { ApiError } from '@/api/client';
import * as plansApi from '@/api/plans';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { PhotoCard } from '@/components/ui/photo-card';
import { ProgressRing } from '@/components/ui/progress-ring';
import { Radius, Spacing, Type } from '@/constants/theme';
import {
  formatNumber,
  intakeForDay,
  longDate,
  mealLabel,
  mealsForToday,
  needsCheckin,
  planDayIndex,
  plannedKcal,
  sessionForToday,
  sessionLabel,
  workoutMeta,
} from '@/features/hoy/hoy';
import { isCoachManaged } from '@/features/coach/invitation';
import { isDone } from '@/features/plan/completion';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// One step of «Tu día»: label on the left, state on the right (done = green
// check, pending = track dot), per canvas §3.4.
function DayStep({ label, done }: { label: string; done: boolean }) {
  const c = useColors();

  return (
    <View
      style={styles.step}
      accessible
      accessibilityLabel={done ? t('hoy.stepDone', { label }) : t('hoy.stepPending', { label })}
    >
      <Text style={[styles.stepLabel, { color: done ? c.inkMuted : c.ink }]}>{label}</Text>
      {done ? (
        <Ionicons name="checkmark-circle" size={24} color={c.green} testID="step-done" />
      ) : (
        <View style={styles.dotSlot}>
          <View style={[styles.dot, { backgroundColor: c.track }]} />
        </View>
      )}
    </View>
  );
}

export default function Hoy() {
  const c = useColors();
  const router = useRouter();
  const { user } = useAuth();

  const [training, setTraining] = useState<plansApi.TrainingPlan | null>(null);
  const [nutrition, setNutrition] = useState<plansApi.NutritionPlan | null>(null);
  const [lastCheckin, setLastCheckin] = useState<checkinsApi.Checkin | null>(null);
  const [loading, setLoading] = useState(true);
  const [generating, setGenerating] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // Set when the engine refuses to generate (409): the coach owns the plans
  // even if the cached user did not say so yet.
  const [refusedByCoach, setRefusedByCoach] = useState(false);
  const coachManaged = isCoachManaged(user) || refusedByCoach;

  const load = useCallback(async () => {
    const [trainingPlan, nutritionPlan, checkins] = await Promise.all([
      plansApi.latestTrainingPlan().catch(() => null),
      plansApi.latestNutritionPlan().catch(() => null),
      checkinsApi.listCheckins().catch(() => []),
    ]);
    setTraining(trainingPlan);
    setNutrition(nutritionPlan);
    setLastCheckin(checkins[0] ?? null);
    setLoading(false);
  }, []);

  // Refetch whenever the screen regains focus: a substitution in the detail
  // must be reflected here without remounting. Every setState runs after an
  // await, so it is not a render-loop effect.
  useFocusEffect(useCallback(() => { load(); }, [load]));

  const generate = async () => {
    setGenerating(true);
    setError(null);
    try {
      const [trainingPlan, nutritionPlan] = await Promise.all([
        plansApi.generateTrainingPlan(),
        plansApi.generateNutritionPlan(),
      ]);
      setTraining(trainingPlan);
      setNutrition(nutritionPlan);
    } catch (e) {
      if (e instanceof ApiError && e.status === 409) {
        setRefusedByCoach(true);
      } else {
        setError(t('hoy.generateError'));
      }
    } finally {
      setGenerating(false);
    }
  };

  if (loading) {
    return (
      <View style={[styles.center, { backgroundColor: c.background }]}>
        <ActivityIndicator color={c.green} />
      </View>
    );
  }

  const today = new Date();
  const session = sessionForToday(training, today);
  const nutritionDay = nutrition ? planDayIndex(nutrition.starts_on, today) : 1;
  const meals = nutrition ? mealsForToday(nutrition, nutritionDay) : [];
  // Consumed kcal come from the backend; older payloads show the planned sum.
  const intake = intakeForDay(nutrition, nutritionDay);
  const kcal = intake ? intake.consumed.kcal : plannedKcal(meals);
  const targetKcal = intake ? intake.target.kcal : (nutrition?.target_kcal ?? 0);
  const workoutDone = isDone(session);
  const hasPlan = Boolean(training || nutrition);

  return (
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={styles.container}>
      <View>
        <Text style={[styles.greeting, { color: c.ink }]}>
          {user?.name ? t('hoy.greetingNamed', { name: user.name }) : t('hoy.greeting')}
        </Text>
        <Text style={[styles.date, { color: c.inkMuted }]}>{longDate(today)}</Text>
      </View>

      {!hasPlan && coachManaged ? (
        <Card title={t('hoy.coachManagedTitle')}>
          <View style={styles.coachManaged}>
            <Ionicons name="clipboard-outline" size={22} color={c.greenText} />
            <Text style={[styles.body, styles.flex, { color: c.inkMuted }]}>
              {user?.coach?.coach_name
                ? t('hoy.coachManagedBodyNamed', { name: user.coach.coach_name })
                : t('hoy.coachManagedBody')}
            </Text>
          </View>
        </Card>
      ) : !hasPlan ? (
        <Card title={t('hoy.emptyTitle')}>
          <Text style={[styles.body, { color: c.inkMuted }]}>{t('hoy.emptyBody')}</Text>
          <Button
            label={t('hoy.emptyCta')}
            onPress={generate}
            loading={generating}
            fullWidth
          />
          {error && <Text style={[styles.error, { color: c.danger }]}>{error}</Text>}
        </Card>
      ) : (
        <>
          {session ? (
            <View style={styles.workout}>
              <PhotoCard
                imageUrl={session.exercises[0]?.exercise.image_url ?? null}
                title={t('hoy.workoutTitle')}
                chipLabel={sessionLabel(session.type)}
                height={180}
              />
              <Text style={[styles.meta, { color: c.inkMuted }]}>
                {workoutMeta(session.duration_minutes ?? 0, session.exercises.length)}
              </Text>
              {workoutDone ? (
                <View style={[styles.doneBadge, { backgroundColor: c.greenSoft }]}>
                  <Ionicons name="checkmark-circle" size={22} color={c.green} />
                  <Text style={[styles.doneLabel, { color: c.greenText }]}>{t('hoy.workoutDone')}</Text>
                </View>
              ) : null}
              <Button
                label={workoutDone ? t('hoy.viewWorkout') : t('hoy.startWorkout')}
                variant={workoutDone ? 'tertiary' : 'primary'}
                onPress={() =>
                  router.push({
                    pathname: '/(app)/training/[id]',
                    params: { id: training!.id, sessionId: session.id },
                  })
                }
                fullWidth
              />
            </View>
          ) : (
            <Card title={t('hoy.restTitle')}>
              <Text style={[styles.body, { color: c.inkMuted }]}>{t('hoy.restBody')}</Text>
            </Card>
          )}

          {nutrition && (
            <Card
              title={t('hoy.caloriesTitle')}
              onPress={() => router.push({ pathname: '/(app)/nutrition/[id]', params: { id: nutrition!.id } })}
            >
              <View style={styles.calories}>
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
                <Text style={[styles.meta, { color: c.inkMuted }]}>
                  {intake ? t('hoy.caloriesConsumed') : t('hoy.caloriesPlanned')} · {t('common.kcal')}
                </Text>
              </View>
            </Card>
          )}

          <View style={styles.section}>
            <Text style={[styles.sectionTitle, { color: c.ink }]}>{t('hoy.dayTitle')}</Text>
            <View style={[styles.dayList, { backgroundColor: c.surface }]}>
              {session && <DayStep label={t('hoy.workoutTitle')} done={workoutDone} />}
              {meals.map((meal) => (
                <DayStep
                  key={meal.id}
                  label={`${mealLabel(meal.type)} · ${meal.recipe.name}`}
                  done={isDone(meal)}
                />
              ))}
            </View>
          </View>

          {meals.length > 0 && (
            <View style={styles.section}>
              <Text style={[styles.sectionTitle, { color: c.ink }]}>{t('hoy.mealsTitle')}</Text>
              <ScrollView
                horizontal
                showsHorizontalScrollIndicator={false}
                contentContainerStyle={styles.carousel}
              >
                {meals.map((meal) => (
                  <View key={meal.id} style={styles.mealCard}>
                    <PhotoCard
                      imageUrl={meal.recipe.image_url}
                      title={meal.recipe.name}
                      chipLabel={mealLabel(meal.type)}
                      height={180}
                      onPress={() =>
                        router.push({ pathname: '/(app)/nutrition/[id]', params: { id: nutrition!.id } })
                      }
                    />
                    <Text style={[styles.meta, { color: isDone(meal) ? c.greenText : c.inkMuted }]}>
                      {isDone(meal) ? `${t('nutrition.mealDone')} · ` : ''}
                      {formatNumber(meal.recipe.kcal)} {t('common.kcal')}
                    </Text>
                  </View>
                ))}
              </ScrollView>
            </View>
          )}

          {needsCheckin(lastCheckin?.date ?? null, today) && (
            <Card title={t('hoy.checkinTitle')}>
              <Text style={[styles.body, { color: c.inkMuted }]}>{t('hoy.checkinBody')}</Text>
              <Button
                label={t('hoy.checkinCta')}
                variant="tertiary"
                onPress={() => router.push('/(app)/checkin')}
                fullWidth
              />
            </Card>
          )}
        </>
      )}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  container: { padding: Spacing.three, gap: Spacing.three, paddingTop: 60, paddingBottom: Spacing.five },
  greeting: Type.title,
  date: Type.secondary,
  workout: { gap: Spacing.two },
  meta: Type.secondary,
  body: Type.body,
  error: Type.secondaryStrong,
  coachManaged: { flexDirection: 'row', alignItems: 'flex-start', gap: Spacing.two },
  flex: { flex: 1 },
  calories: { alignItems: 'center', gap: Spacing.one },
  section: { gap: Spacing.two },
  sectionTitle: Type.subtitle,
  dayList: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  step: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two, minHeight: 28 },
  dotSlot: { width: 24, alignItems: 'center' },
  dot: { width: 8, height: 8, borderRadius: Radius.pill },
  stepLabel: { ...Type.bodyMedium, flex: 1 },
  doneBadge: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    alignSelf: 'flex-start',
    borderRadius: Radius.pill,
    paddingVertical: Spacing.one,
    paddingHorizontal: Spacing.three,
  },
  doneLabel: Type.secondaryStrong,
  carousel: { gap: Spacing.two, paddingRight: Spacing.three },
  mealCard: { width: 200, gap: Spacing.one },
});
