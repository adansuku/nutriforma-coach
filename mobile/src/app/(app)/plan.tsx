import { useCallback, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useFocusEffect, useRouter } from 'expo-router';
import * as checkinsApi from '@/api/checkins';
import * as plansApi from '@/api/plans';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { PhotoCard } from '@/components/ui/photo-card';
import { ProgressRing } from '@/components/ui/progress-ring';
import { Radius, Spacing, Type } from '@/constants/theme';
import {
  formatNumber,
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
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

function DayStep({ label }: { label: string }) {
  const c = useColors();

  return (
    <View style={styles.step}>
      <View style={[styles.dot, { backgroundColor: c.track }]} />
      <Text style={[styles.stepLabel, { color: c.ink }]}>{label}</Text>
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
    } catch {
      setError(t('hoy.generateError'));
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
  const meals = nutrition ? mealsForToday(nutrition, planDayIndex(nutrition.starts_on, today)) : [];
  const hasPlan = Boolean(training || nutrition);

  return (
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={styles.container}>
      <View>
        <Text style={[styles.greeting, { color: c.ink }]}>
          {user?.name ? t('hoy.greetingNamed', { name: user.name }) : t('hoy.greeting')}
        </Text>
        <Text style={[styles.date, { color: c.inkMuted }]}>{longDate(today)}</Text>
      </View>

      {!hasPlan ? (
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
              <Button
                label={t('hoy.startWorkout')}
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
                  value={nutrition.target_kcal > 0 ? plannedKcal(meals) / nutrition.target_kcal : 0}
                  size={120}
                  label={t('hoy.caloriesValue', {
                    value: formatNumber(plannedKcal(meals)),
                    target: formatNumber(nutrition.target_kcal),
                  })}
                />
                <Text style={[styles.meta, { color: c.inkMuted }]}>
                  {t('hoy.caloriesPlanned')} · {t('common.kcal')}
                </Text>
              </View>
            </Card>
          )}

          <View style={styles.section}>
            <Text style={[styles.sectionTitle, { color: c.ink }]}>{t('hoy.dayTitle')}</Text>
            <View style={[styles.dayList, { backgroundColor: c.surface }]}>
              {session && <DayStep label={t('hoy.workoutTitle')} />}
              {meals.map((meal) => (
                <DayStep key={meal.id} label={`${mealLabel(meal.type)} · ${meal.recipe.name}`} />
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
                    <Text style={[styles.meta, { color: c.inkMuted }]}>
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
  calories: { alignItems: 'center', gap: Spacing.one },
  section: { gap: Spacing.two },
  sectionTitle: Type.subtitle,
  dayList: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  step: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two },
  dot: { width: 8, height: 8, borderRadius: Radius.pill },
  stepLabel: Type.bodyMedium,
  carousel: { gap: Spacing.two, paddingRight: Spacing.three },
  mealCard: { width: 200, gap: Spacing.one },
});
