import { useRef, useState } from 'react';
import { Linking, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useLocalSearchParams } from 'expo-router';
import { ApiError, errorKind, type ErrorKind } from '@/api/client';
import * as exercisesApi from '@/api/exercises';
import * as substitutionsApi from '@/api/substitutions';
import { Button } from '@/components/ui/button';
import { EmptyState } from '@/components/ui/empty-state';
import { ErrorState } from '@/components/ui/error-state';
import { MetricRow, MetricTile } from '@/components/ui/metric-tile';
import { PhotoCard } from '@/components/ui/photo-card';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Skeleton, SkeletonBlock } from '@/components/ui/skeleton';
import { Radius, Spacing, Type } from '@/constants/theme';
import { equipmentLabel, instructionSteps, muscleLabel } from '@/features/plan/labels';
import { decodeDose, describeDose } from '@/features/plan/prescription';
import { announceChange } from '@/features/plan/change-notice';
import { EXERCISE_REASONS } from '@/features/plan/substitution-reasons';
import { Alternative, SubstitutionSheet } from '@/features/plan/substitution-sheet';
import { StepsList } from '@/features/plan/steps-list';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useGoBack } from '@/hooks/use-go-back';
import { useResource } from '@/hooks/use-resource';

const PHOTO_HEIGHT = 200;

type Params = {
  id: string;
  sessionExerciseId?: string;
  /** The row's whole prescription, from `encodeDose` (B33). */
  dose?: string;
  allowChange?: string;
};

// The route stays mounted in the Tabs: opening another exercise only changes the
// params, so the key starts it clean instead of showing the previous one.
export default function ExerciseDetail() {
  const params = useLocalSearchParams<Params>();

  return <ExerciseContent key={`${params.id}:${params.sessionExerciseId ?? ''}`} {...params} />;
}

// Loading keeps the layout: photo, tiles and steps as grey shapes.
function ExerciseSkeleton() {
  return (
    <View style={styles.container}>
      <Skeleton style={styles.stack}>
        <SkeletonBlock height={PHOTO_HEIGHT} radius={Radius.lg} onBackground />
        <View style={styles.skeletonTiles}>
          <SkeletonBlock height={72} radius={Radius.md} onBackground style={styles.skeletonTile} />
          <SkeletonBlock height={72} radius={Radius.md} onBackground style={styles.skeletonTile} />
        </View>
        {[0, 1, 2].map((row) => (
          <SkeletonBlock key={row} height={48} radius={Radius.sm} onBackground />
        ))}
      </Skeleton>
    </View>
  );
}

function ExerciseContent({ id, sessionExerciseId, dose: rawDose, allowChange }: Params) {
  const c = useColors();
  const goBack = useGoBack('/(app)/plan');

  // Reloaded on every focus. A 404 is «this exercise does not exist»; any other
  // failure is an error with Reintentar (B36).
  const resource = useResource(() => exercisesApi.getExercise(String(id)), [id], {
    onFocus: true,
    notFoundAsEmpty: true,
  });
  const exercise = resource.data;
  const [sheetOpen, setSheetOpen] = useState(false);
  const [alternatives, setAlternatives] = useState<Alternative[] | null>(null);
  const [alternativesError, setAlternativesError] = useState<ErrorKind | null>(null);
  const alternativesRequest = useRef(0);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const steps = instructionSteps(exercise?.instructions);
  // Free text in the catalog: only web links are opened.
  const videoUrl = /^https?:\/\//i.test(exercise?.video_url?.trim() ?? '') ? exercise!.video_url!.trim() : null;
  const canChange = Boolean(sessionExerciseId) && allowChange === 'true';
  // The whole prescription of the session row, not only sets × reps (B33):
  // the volume and load first, then rest, reserve, effort, time, elevation…
  const dose = decodeDose(rawDose);
  const summary = dose ? describeDose(dose) : null;
  const facts = [
    summary?.main ? { key: 'dose', label: t('exercise.today'), value: summary.main } : null,
    ...(summary?.details ?? []).map((detail) => ({ key: detail.key, label: detail.label, value: detail.value })),
    exercise?.muscle_group ? { key: 'muscle', label: t('exercise.muscle'), value: muscleLabel(exercise.muscle_group) } : null,
    exercise?.equipment ? { key: 'equipment', label: t('training.material'), value: equipmentLabel(exercise.equipment) } : null,
  ].filter((fact) => fact !== null);

  // Failing alternatives are an error with Reintentar, never «No hay alternativas» (B31).
  const loadAlternatives = async () => {
    const request = ++alternativesRequest.current;
    setAlternatives(null);
    setAlternativesError(null);
    try {
      const list = await exercisesApi.listExercises({ alternative_to: String(id) });
      if (request !== alternativesRequest.current) return;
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
    } catch (e) {
      if (request === alternativesRequest.current) setAlternativesError(errorKind(e));
    }
  };

  const openChange = () => {
    setSheetOpen(true);
    setError(null);
    loadAlternatives();
  };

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
      // The session it returns to says the change is done (B37).
      announceChange('exercise');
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
      {resource.status === 'loading' ? (
        <ExerciseSkeleton />
      ) : resource.status === 'error' ? (
        <ErrorState kind={resource.kind} onRetry={resource.reload} />
      ) : !exercise ? (
        <EmptyState
          icon="barbell-outline"
          title={t('exercise.notFound')}
          message={t('exercise.notFoundBody')}
          actionLabel={t('exercise.backToTraining')}
          onAction={goBack}
        />
      ) : (
        <ScrollView contentContainerStyle={styles.container}>
          <Reveal style={styles.stack}>
            <PhotoCard imageUrl={exercise.image_url} title={exercise.name} height={PHOTO_HEIGHT} />

            {/* The same tiles as the session (B34). */}
            {facts.length > 0 ? (
              <MetricRow>
                {facts.map((fact) => (
                  <MetricTile key={fact.key} label={fact.label} value={fact.value} />
                ))}
              </MetricRow>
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
        kind="exercise"
        alternatives={alternatives}
        loadError={alternativesError}
        onRetry={loadAlternatives}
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
  container: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.three, paddingBottom: Spacing.five },
  stack: { gap: Spacing.three },
  skeletonTiles: { flexDirection: 'row', gap: Spacing.two },
  skeletonTile: { flex: 1 },
  body: Type.body,
  heading: Type.subtitle,
});
