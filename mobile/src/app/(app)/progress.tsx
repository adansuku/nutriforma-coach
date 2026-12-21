import { useState } from 'react';
import { useRouter } from 'expo-router';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { errorMessage, type ErrorKind } from '@/api/client';
import * as goalsApi from '@/api/goals';
import * as measurementsApi from '@/api/measurements';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { Chip } from '@/components/ui/chip';
import { ErrorState } from '@/components/ui/error-state';
import { Field } from '@/components/ui/field';
import { InlineNotice } from '@/components/ui/inline-notice';
import { MetricRow, MetricTile } from '@/components/ui/metric-tile';
import { NumberStepper } from '@/components/ui/number-stepper';
import { PhotoCard } from '@/components/ui/photo-card';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Sheet } from '@/components/ui/sheet';
import { SkeletonCard, SkeletonMetric } from '@/components/ui/skeleton';
import { Tag } from '@/components/ui/tag';
import { Radius, Spacing, Type } from '@/constants/theme';
import { formatWeight } from '@/features/checkin/format';
import { longDate, parseIsoDate } from '@/features/hoy/hoy';
import { ComplianceBlocks } from '@/features/progress/compliance';
import { goalEventLabel, goalPhaseLabel } from '@/features/progress/labels';
import { LineChart } from '@/features/progress/line-chart';
import { loadSportName } from '@/features/progress/sport';
import { useColors } from '@/hooks/use-colors';
import { useResource } from '@/hooks/use-resource';
import { t, type Key } from '@/i18n';

const RANGES = [4, 8, 12] as const;

const WEIGHT_MAX = 400;
const WEIGHT_STEP = 0.1;

const SERIES: { key: Exclude<keyof measurementsApi.ProgressSeries, 'compliance'>; label: Key }[] = [
  { key: 'weight', label: 'progress.weight' },
  { key: 'adherence', label: 'progress.adherence' },
  { key: 'performance', label: 'progress.performance' },
  { key: 'energy', label: 'progress.energy' },
];

const ERROR_BODY: Record<ErrorKind, Key> = {
  offline: 'common.offlineBody',
  timeout: 'common.timeoutBody',
  server: 'common.serverBody',
  http: 'common.serverBody',
};

function isoDate(date: Date): string {
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');

  return `${date.getFullYear()}-${month}-${day}`;
}

const kg = (value: number) => t('progress.weightValue', { weight: formatWeight(value) });

// One line of text for screen readers instead of an opaque SVG.
function describeSeries(
  label: string,
  points: measurementsApi.ProgressPoint[],
  format: (value: number) => string,
): string {
  if (points.length === 0) return t('progress.chartEmpty', { label });
  const first = points[0];
  const last = points[points.length - 1];

  return t('progress.chartAccessible', {
    label,
    count: points.length,
    from: format(first.value),
    fromDate: longDate(parseIsoDate(first.date)),
    to: format(last.value),
    toDate: longDate(parseIsoDate(last.date)),
  });
}

/** Weighed measurements, newest first: the API does not promise an order. */
function weighed(list: measurementsApi.Measurement[]) {
  return list
    .filter((m): m is measurementsApi.Measurement & { date: string; weight: number } => m.date !== null && m.weight !== null)
    .sort((a, b) => b.date.localeCompare(a.date));
}

// One block that did not load (C12): what failed, what to do and Reintentar,
// in place, so the rest of the screen stays usable and no "empty" copy or
// create action appears for data we could not read.
function BlockError({ title, kind, onRetry }: { title: string; kind: ErrorKind | null; onRetry: () => void }) {
  return (
    <Card>
      <InlineNotice tone="danger" title={title} message={t(ERROR_BODY[kind ?? 'server'])} />
      <Button label={t('common.retry')} variant="tertiary" onSurface onPress={onRetry} fullWidth />
    </Card>
  );
}

export default function Progress() {
  const c = useColors();
  const router = useRouter();

  const [range, setRange] = useState<(typeof RANGES)[number]>(12);
  // Each block has its own request and its own state (C12). On every focus:
  // compliance changes when something is marked done and the tab stays mounted.
  const measurements = useResource(() => measurementsApi.listMeasurements(), [], { onFocus: true });
  const series = useResource(
    () => {
      const from = new Date();
      from.setDate(from.getDate() - range * 7);
      return measurementsApi.getProgress({ from: isoDate(from) });
    },
    [range],
    { onFocus: true },
  );
  const goals = useResource(() => goalsApi.listGoals(), [], { onFocus: true });
  const sport = useResource(loadSportName, []);

  const [formOpen, setFormOpen] = useState(false);
  const [weight, setWeight] = useState<number | null>(null);
  const [bodyFatPct, setBodyFatPct] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const weightValid = weight !== null && weight > 0 && weight <= WEIGHT_MAX;

  // C15: compliance is always the last 8 weeks (backend), whatever the range.
  // Keep the last one read, so changing the range never blanks it while the
  // charts reload.
  const [compliance, setCompliance] = useState<measurementsApi.ProgressSeries['compliance'] | undefined>(undefined);
  const freshCompliance = series.status === 'ready' ? series.data?.compliance : undefined;
  if (freshCompliance && freshCompliance !== compliance) setCompliance(freshCompliance);

  const submit = async () => {
    if (!weightValid || submitting) return;
    setSubmitting(true);
    setError(null);
    try {
      const input: measurementsApi.MeasurementInput = {
        date: isoDate(new Date()),
        weight,
      };
      if (bodyFatPct) input.body_fat_pct = Number(bodyFatPct.replace(',', '.'));

      const created = await measurementsApi.createMeasurement(input);
      // Show the saved row right away (the list is newest first): if the
      // reload below fails, the athlete still sees it and does not save twice.
      measurements.setData((list) => [created, ...(list ?? []).filter((m) => m.id !== created.id)]);
      closeForm();
      // Reloads never throw: a failure keeps the data and is not a failed save.
      measurements.reload();
      series.reload();
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setSubmitting(false);
    }
  };

  const openForm = () => {
    setError(null);
    setFormOpen(true);
  };

  const closeForm = () => {
    setWeight(null);
    setBodyFatPct('');
    setError(null);
    setFormOpen(false);
  };

  const retryAll = () => {
    measurements.reload();
    series.reload();
    goals.reload();
  };

  // Root tab: common header without «back» (C19), in every state (C11/C21).
  const header = <ScreenHeader title={t('progress.title')} showBack={false} />;
  const blocks = [measurements, series, goals];

  if (blocks.every((block) => block.status === 'loading')) {
    return (
      <View style={[styles.screen, { backgroundColor: c.background }]}>
        {header}
        <View style={styles.container}>
          <SkeletonMetric />
          <SkeletonCard />
          <SkeletonCard lines={3} />
        </View>
      </View>
    );
  }

  if (blocks.every((block) => block.status === 'error')) {
    return (
      <View style={[styles.screen, { backgroundColor: c.background }]}>
        {header}
        <ErrorState kind={measurements.kind} onRetry={retryAll} />
      </View>
    );
  }

  // Sessions done is the figure every sport has today (C18); its own metrics
  // (load, elevation, matches) need backend aggregates: NUTRI-119.
  const sessionsTile =
    compliance?.has_data ? (
      <MetricTile
        onSurface
        label={sport.data ? t('progress.sessionsLabel', { sport: sport.data }) : t('progress.sessionsLabelGeneric')}
        value={
          compliance.workouts_done === 1
            ? t('progress.sessionsOne')
            : t('progress.sessions', { count: compliance.workouts_done })
        }
      />
    ) : null;

  const summary = (() => {
    if (measurements.status === 'loading') return <SkeletonCard />;
    if (measurements.status === 'error') {
      return <BlockError title={t('progress.measurementsError')} kind={measurements.kind} onRetry={measurements.reload} />;
    }

    const [last, previous] = weighed(measurements.data ?? []);
    const delta = last && previous ? last.weight - previous.weight : null;

    return (
      <>
        {last ? (
          <Card>
            <MetricRow>
              <MetricTile onSurface label={t('progress.weight')} value={kg(last.weight)} />
              {sessionsTile}
            </MetricRow>
            {delta !== null && Math.abs(delta) >= 0.05 && (
              <Tag label={t('progress.delta', { delta: `${delta > 0 ? '+' : ''}${formatWeight(delta)}` })} />
            )}
            <Text style={[styles.muted, { color: c.inkMuted }]}>
              {t('progress.lastMeasure', { date: longDate(parseIsoDate(last.date)) })}
            </Text>
          </Card>
        ) : (
          <Card title={t('progress.emptyTitle')}>
            <Text style={[styles.muted, { color: c.inkMuted }]}>{t('progress.emptyBody')}</Text>
            {sessionsTile && <MetricRow>{sessionsTile}</MetricRow>}
          </Card>
        )}
        {/* The one green action of the screen (C21). */}
        <Button label={t('progress.register')} onPress={openForm} fullWidth />
      </>
    );
  })();

  const goalBlock = (() => {
    if (goals.status === 'loading') return <SkeletonCard />;
    if (goals.status === 'error') {
      // Never «Crear objetivo» when we could not read the goals (C12): it
      // could duplicate the one the athlete already has.
      return <BlockError title={t('progress.goalsError')} kind={goals.kind} onRetry={goals.reload} />;
    }

    // The soonest active goal wins; the list is not guaranteed to be sorted.
    const todayIso = isoDate(new Date());
    const goal =
      [...(goals.data ?? [])]
        .filter((item) => item.status === 'active' && item.target_date >= todayIso)
        .sort((a, b) => a.target_date.localeCompare(b.target_date))[0] ?? null;

    if (!goal) {
      return (
        <Card title={t('progress.noGoalTitle')}>
          <Text style={[styles.muted, { color: c.inkMuted }]}>{t('progress.noGoalBody')}</Text>
          <Button
            label={t('progress.noGoalAction')}
            variant="secondary"
            onPress={() => router.push('/(app)/goal')}
            fullWidth
          />
        </Card>
      );
    }

    return (
      <Pressable
        onPress={() => router.push('/(app)/goal')}
        accessibilityRole="button"
        accessibilityHint={t('progress.goalOpen')}
      >
        <PhotoCard
          imageUrl={null}
          title={goalEventLabel(goal.event_type)}
          chipLabel={t('progress.goalChip')}
          height={160}
        />
        <View style={[styles.goalBody, { backgroundColor: c.surface }]}>
          <Text style={[styles.bodyStrong, { color: c.ink }]}>
            {t('progress.goalDate', { date: longDate(parseIsoDate(goal.target_date)) })}
          </Text>
          {goal.viability.weeks_available !== null && (
            <Text style={[styles.muted, { color: c.inkMuted }]}>
              {goal.viability.weeks_available === 1
                ? t('progress.goalWeek')
                : t('progress.goalWeeks', { weeks: goal.viability.weeks_available })}
            </Text>
          )}
          {goal.current_phase ? (
            <Text style={[styles.bodyStrong, { color: c.greenText }]}>
              {t('progress.goalPhase', { phase: goalPhaseLabel(goal.current_phase.phase_type) })}
            </Text>
          ) : null}
          {goal.viability.message ? (
            <Text style={[styles.muted, { color: c.inkMuted }]}>{goal.viability.message}</Text>
          ) : null}
        </View>
      </Pressable>
    );
  })();

  const seriesBlock = (() => {
    if (series.status === 'loading') return <SkeletonCard lines={3} />;
    if (series.status === 'error') {
      return <BlockError title={t('progress.seriesError')} kind={series.kind} onRetry={series.reload} />;
    }

    return (
      <>
        {SERIES.map((item) => {
          const points = series.data?.[item.key] ?? [];
          const label = t(item.label);
          const format = (value: number) =>
            item.key === 'weight' ? kg(value) : t('progress.score', { value: formatWeight(value) });

          return (
            <Card key={item.key} title={label}>
              <View
                accessible
                accessibilityRole="image"
                accessibilityLabel={describeSeries(label, points, format)}
              >
                <View accessibilityElementsHidden importantForAccessibility="no-hide-descendants">
                  <LineChart data={points} color={c.green} height={96} formatValue={format} />
                </View>
              </View>
            </Card>
          );
        })}
      </>
    );
  })();

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      {header}
      <ScrollView contentContainerStyle={styles.container}>
        {summary}
        {goalBlock}

        {/* C15: compliance is always the last 8 weeks, so it sits apart,
            above the range, which only scopes the charts. */}
        {compliance && (
          <View style={styles.section}>
            <Text accessibilityRole="header" style={[styles.sectionTitle, { color: c.ink }]}>
              {t('progress.complianceSection')}
            </Text>
            <ComplianceBlocks compliance={compliance} />
          </View>
        )}

        <View style={styles.section}>
          <Text accessibilityRole="header" style={[styles.sectionTitle, { color: c.ink }]}>
            {t('progress.chartsSection')}
          </Text>
          <View style={styles.ranges}>
            {RANGES.map((weeks) => (
              <Chip
                key={weeks}
                label={t('progress.range', { weeks })}
                selected={range === weeks}
                onPress={() => setRange(weeks)}
              />
            ))}
          </View>
          {seriesBlock}
        </View>
      </ScrollView>

      {/* C13: the shared sheet (veil token, no motion under Reduce Motion). */}
      <Sheet visible={formOpen} onClose={closeForm} title={t('progress.measureTitle')} testID="measure-sheet">
        <KeyboardAvoidingView behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
          <ScrollView
            contentContainerStyle={styles.sheetContent}
            keyboardShouldPersistTaps="handled"
            keyboardDismissMode="interactive"
            automaticallyAdjustKeyboardInsets
          >
            <NumberStepper
              label={t('progress.weightLabel')}
              unit={t('progress.kg')}
              value={weight}
              onChange={setWeight}
              step={WEIGHT_STEP}
              min={WEIGHT_STEP}
              max={WEIGHT_MAX}
            />
            <Field
              label={t('progress.bodyFatLabel')}
              keyboardType="decimal-pad"
              value={bodyFatPct}
              onChangeText={setBodyFatPct}
            />
            {error && <InlineNotice tone="danger" title={t('progress.saveError')} message={error} />}
            <Button
              label={t('progress.saveMeasure')}
              onPress={submit}
              loading={submitting}
              disabled={!weightValid}
              fullWidth
            />
            <Button label={t('common.cancel')} variant="tertiary" onPress={closeForm} fullWidth />
          </ScrollView>
        </KeyboardAvoidingView>
      </Sheet>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: {
    paddingHorizontal: Spacing.screen,
    paddingTop: Spacing.two,
    gap: Spacing.three,
    paddingBottom: Spacing.five,
  },
  section: { gap: Spacing.three },
  sectionTitle: Type.subtitle,
  // 48 px chips (T4) with 8 px between them.
  ranges: { flexDirection: 'row', gap: Spacing.two, flexWrap: 'wrap' },
  muted: Type.secondary,
  bodyStrong: Type.bodyStrong,
  goalBody: { borderBottomLeftRadius: Radius.lg, borderBottomRightRadius: Radius.lg, padding: Spacing.three, gap: Spacing.half },
  sheetContent: { gap: Spacing.two },
});
