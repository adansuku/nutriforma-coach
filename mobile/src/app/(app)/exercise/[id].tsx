import { useCallback, useState } from 'react';
import { ActivityIndicator, Linking, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useFocusEffect, useLocalSearchParams } from 'expo-router';
import { ApiError } from '@/api/client';
import * as exercisesApi from '@/api/exercises';
import * as substitutionsApi from '@/api/substitutions';
import { Button } from '@/components/ui/button';
import { PhotoCard } from '@/components/ui/photo-card';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Radius, Spacing, Type } from '@/constants/theme';
import { equipmentLabel, instructionSteps, muscleLabel } from '@/features/plan/labels';
import { EXERCISE_REASONS } from '@/features/plan/substitution-reasons';
import { Alternative, SubstitutionSheet } from '@/features/plan/substitution-sheet';
import { StepsList } from '@/features/plan/steps-list';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useGoBack } from '@/hooks/use-go-back';

type Params = {
  id: string;
  sessionExerciseId?: string;
  sets?: string;
  reps?: string;
  allowChange?: string;
};

// The route stays mounted in the Tabs: opening another exercise only changes the
// params, so the key starts it clean instead of showing the previous one.
export default function ExerciseDetail() {
  const params = useLocalSearchParams<Params>();

  return <ExerciseContent key={`${params.id}:${params.sessionExerciseId ?? ''}`} {...params} />;
}

function ExerciseContent({ id, sessionExerciseId, sets, reps, allowChange }: Params) {
  const c = useColors();
  const goBack = useGoBack('/(app)/plan');

  const [exercise, setExercise] = useState<exercisesApi.ExerciseDetail | null | undefined>(undefined);
  const [sheetOpen, setSheetOpen] = useState(false);
  const [alternatives, setAlternatives] = useState<Alternative[] | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // On every focus, so a failed load is retried when the screen is reopened.
  useFocusEffect(
    useCallback(() => {
      let cancelled = false;
      exercisesApi
        .getExercise(String(id))
        .catch(() => null)
        .then((data) => {
          if (!cancelled) setExercise((current) => data ?? current ?? null);
        });

      return () => {
        cancelled = true;
      };
    }, [id]),
  );

  const steps = instructionSteps(exercise?.instructions);
  // Free text in the catalog: only web links are opened.
  const videoUrl = /^https?:\/\//i.test(exercise?.video_url?.trim() ?? '') ? exercise!.video_url!.trim() : null;
  const canChange = Boolean(sessionExerciseId) && allowChange === 'true';
  const today = sets && reps ? t('training.sets', { sets, reps }) : reps ? t('training.reps', { reps }) : null;
  const facts = [
    exercise?.muscle_group ? { label: t('exercise.muscle'), value: muscleLabel(exercise.muscle_group) } : null,
    exercise?.equipment ? { label: t('training.material'), value: equipmentLabel(exercise.equipment) } : null,
    today ? { label: t('exercise.today'), value: today } : null,
  ].filter((fact) => fact !== null);

  const openChange = useCallback(async () => {
    setSheetOpen(true);
    setAlternatives(null);
    setError(null);
    const list = await exercisesApi
      .listExercises({ muscle_group: exercise?.muscle_group ?? undefined })
      .catch(() => []);
    setAlternatives(
      list
        .filter((item) => item.id !== String(id))
        .map((item) => ({
          id: item.id,
          title: item.name,
          subtitle: equipmentLabel(item.equipment),
          imageUrl: item.image_url,
        })),
    );
  }, [id, exercise?.muscle_group]);

  const confirm = async (exerciseId: string, reason: string | null) => {
    if (!sessionExerciseId) return;
    setBusy(true);
    setError(null);
    try {
      await substitutionsApi.substituteExercise(sessionExerciseId, {
        exercise_id: exerciseId,
        reason: (reason as substitutionsApi.SubstitutionReason) || undefined,
      });
      setSheetOpen(false);
      goBack();
    } catch (e) {
      // A locked session answers 422 with the reason, already translated.
      setError(e instanceof ApiError && e.status === 422 ? e.message : t('common.changeError'));
    } finally {
      setBusy(false);
    }
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('exercise.title')} fallback="/(app)/plan" />
      {exercise === undefined ? (
        <View style={styles.center}>
          <ActivityIndicator color={c.green} />
        </View>
      ) : !exercise ? (
        <View style={styles.container}>
          <Text style={[styles.body, { color: c.inkMuted }]}>{t('exercise.notFound')}</Text>
        </View>
      ) : (
        <ScrollView contentContainerStyle={styles.container}>
          <Reveal style={styles.stack}>
            <PhotoCard imageUrl={exercise.image_url} title={exercise.name} height={200} />

            {facts.length > 0 ? (
              <View style={styles.facts}>
                {facts.map((fact) => (
                  <View key={fact.label} style={[styles.fact, { backgroundColor: c.surface }]} accessible>
                    <Text style={[styles.factLabel, { color: c.inkMuted }]}>{fact.label}</Text>
                    <Text style={[styles.factValue, { color: c.ink }]}>{fact.value}</Text>
                  </View>
                ))}
              </View>
            ) : null}

            {videoUrl ? (
              <Button
                label={t('exercise.watchVideo')}
                variant="secondary"
                onPress={() => Linking.openURL(videoUrl).catch(() => {})}
              />
            ) : null}
            {canChange ? <Button label={t('common.change')} variant="tertiary" onPress={openChange} /> : null}

            <Text style={[styles.heading, { color: c.ink }]} accessibilityRole="header">
              {t('exercise.steps')}
            </Text>
            {steps.length === 0 ? (
              <Text style={[styles.body, { color: c.inkMuted }]}>{t('exercise.noInstructions')}</Text>
            ) : (
              <StepsList steps={steps} />
            )}
          </Reveal>
        </ScrollView>
      )}

      <SubstitutionSheet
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
  container: { padding: Spacing.three, paddingBottom: Spacing.five },
  stack: { gap: Spacing.three },
  body: Type.body,
  heading: Type.subtitle,
  facts: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.two },
  fact: { borderRadius: Radius.md, paddingVertical: Spacing.two, paddingHorizontal: Spacing.three, minWidth: 96 },
  factLabel: Type.label,
  factValue: Type.bodyStrong,
});
