import { useCallback, useEffect, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useLocalSearchParams } from 'expo-router';
import * as exercisesApi from '@/api/exercises';
import * as plansApi from '@/api/plans';
import * as substitutionsApi from '@/api/substitutions';
import { PhotoCard } from '@/components/ui/photo-card';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Radius, Spacing, Type } from '@/constants/theme';
import { EXERCISE_REASONS } from '@/features/plan/substitution-reasons';
import { equipmentLabel, intensityLabel } from '@/features/plan/labels';
import { Alternative, SubstitutionSheet } from '@/features/plan/substitution-sheet';
import { sessionLabel, workoutMeta } from '@/features/hoy/hoy';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

export default function TrainingDetail() {
  const c = useColors();
  const { id, sessionId } = useLocalSearchParams<{ id: string; sessionId: string }>();

  const [plan, setPlan] = useState<plansApi.TrainingPlan | null | undefined>(undefined);
  const [sheetOpen, setSheetOpen] = useState(false);
  const [active, setActive] = useState<plansApi.PlannedExercise | null>(null);
  const [alternatives, setAlternatives] = useState<Alternative[] | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    const data = await plansApi.getTrainingPlan(String(id)).catch(() => null);
    setPlan(data);
  }, [id]);

  // eslint-disable-next-line react-hooks/set-state-in-effect
  useEffect(() => { load(); }, [load]);

  const session = plan?.sessions.find((item) => item.id === String(sessionId)) ?? null;
  const exercises = session?.exercises ?? [];
  const rpes = exercises.map((item) => item.rpe).filter((value): value is number => value !== null);
  const averageRpe = rpes.length ? rpes.reduce((total, value) => total + value, 0) / rpes.length : null;
  const equipment = exercises[0]?.exercise.equipment ?? null;

  const openChange = async (exercise: plansApi.PlannedExercise) => {
    setActive(exercise);
    setSheetOpen(true);
    setAlternatives(null);
    setError(null);
    const list = await exercisesApi
      .listExercises({ muscle_group: exercise.exercise.muscle_group ?? undefined })
      .catch(() => []);
    setAlternatives(
      list
        .filter((item) => item.id !== exercise.exercise.id)
        .map((item) => ({
          id: item.id,
          title: item.name,
          subtitle: equipmentLabel(item.equipment),
          imageUrl: item.image_url,
        })),
    );
  };

  const confirm = async (exerciseId: string, reason: string | null) => {
    if (!active) return;
    setBusy(true);
    setError(null);
    try {
      await substitutionsApi.substituteExercise(active.session_exercise_id, {
        exercise_id: exerciseId,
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
      <ScreenHeader title={t('training.title')} />
      {plan === undefined ? (
        <View style={styles.center}>
          <ActivityIndicator color={c.green} />
        </View>
      ) : !session ? (
        <View style={styles.container}>
          <Text style={[styles.body, { color: c.inkMuted }]}>{t('training.notFound')}</Text>
        </View>
      ) : (
        <ScrollView contentContainerStyle={styles.container}>
          <PhotoCard
            imageUrl={exercises[0]?.exercise.image_url ?? null}
            title={sessionLabel(session.type)}
            height={180}
          />
          {session.duration_minutes != null ? (
            <Text style={[styles.muted, { color: c.inkMuted }]}>
              {workoutMeta(session.duration_minutes, exercises.length)}
            </Text>
          ) : null}

          <View style={styles.metrics}>
            {[
              {
                label: t('training.duration'),
                value: session.duration_minutes != null
                  ? t('training.minutes', { minutes: session.duration_minutes })
                  : t('common.unknown'),
              },
              { label: t('training.intensity'), value: intensityLabel(averageRpe) },
              { label: t('training.material'), value: equipmentLabel(equipment) },
            ].map((metric) => (
              <View key={metric.label} style={[styles.metric, { backgroundColor: c.surface }]}>
                <Text style={[styles.metricLabel, { color: c.inkMuted }]}>{metric.label}</Text>
                <Text style={[styles.metricValue, { color: c.ink }]}>{metric.value}</Text>
              </View>
            ))}
          </View>

          {exercises.length > 0 ? (
            <View style={styles.list}>
              <Text style={[styles.sectionTitle, { color: c.ink }]}>{t('training.exercises')}</Text>
              {exercises.map((item, index) => (
                <View key={item.session_exercise_id} style={styles.row}>
                  <Text style={[styles.number, { color: c.greenText }]}>{index + 1}</Text>
                  <View style={styles.rowBody}>
                    <Text style={[styles.rowTitle, { color: c.ink }]}>{item.exercise.name}</Text>
                    {item.sets !== null && item.reps !== null ? (
                      <Text style={[styles.muted, { color: c.inkMuted }]}>
                        {item.rest_seconds !== null
                          ? t('training.setsRest', {
                              sets: item.sets,
                              reps: item.reps,
                              seconds: item.rest_seconds,
                            })
                          : t('training.sets', { sets: item.sets, reps: item.reps })}
                      </Text>
                    ) : null}
                  </View>
                  <Pressable onPress={() => openChange(item)} accessibilityRole="button">
                    <Text style={[styles.link, { color: c.greenText }]}>{t('common.change')}</Text>
                  </Pressable>
                </View>
              ))}
              <Text style={[styles.tip, { color: c.inkMuted }]}>{t('training.tip')}</Text>
            </View>
          ) : (
            <Text style={[styles.body, { color: c.inkMuted }]}>{t('training.noExercises')}</Text>
          )}
        </ScrollView>
      )}

      <SubstitutionSheet
        key={active?.session_exercise_id ?? 'closed'}
        visible={sheetOpen}
        title={t('change.exerciseTitle')}
        alternatives={alternatives}
        reasons={EXERCISE_REASONS}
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
  muted: Type.secondary,
  body: Type.body,
  metrics: { flexDirection: 'row', gap: Spacing.two },
  metric: { flex: 1, borderRadius: Radius.md, padding: Spacing.two, gap: Spacing.half },
  metricLabel: Type.label,
  metricValue: Type.bodyStrong,
  list: { gap: Spacing.two },
  sectionTitle: Type.subtitle,
  row: { flexDirection: 'row', alignItems: 'flex-start', gap: Spacing.two },
  number: { ...Type.subtitle, width: 28 },
  rowBody: { flex: 1, gap: Spacing.half },
  rowTitle: Type.bodyStrong,
  link: Type.secondaryStrong,
  tip: Type.secondary,
});
