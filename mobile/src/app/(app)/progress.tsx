import { useCallback, useState } from 'react';
import { useFocusEffect, useRouter } from 'expo-router';
import {
  ActivityIndicator,
  KeyboardAvoidingView,
  Modal,
  Platform,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  View,
} from 'react-native';
import * as goalsApi from '@/api/goals';
import * as measurementsApi from '@/api/measurements';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { Chip } from '@/components/ui/chip';
import { Field } from '@/components/ui/field';
import { PhotoCard } from '@/components/ui/photo-card';
import { ScreenHeader } from '@/components/ui/screen-header';
import { AppMaxWidth, Radius, Spacing, Type } from '@/constants/theme';
import { formatWeight } from '@/features/checkin/format';
import { ComplianceBlocks } from '@/features/progress/compliance';
import { goalEventLabel, goalPhaseLabel } from '@/features/progress/labels';
import { LineChart } from '@/features/progress/line-chart';
import { formatNumber, longDate } from '@/features/hoy/hoy';
import { t, type Key } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

const RANGES = [4, 8, 12] as const;

const SERIES: { key: Exclude<keyof measurementsApi.ProgressSeries, 'compliance'>; label: Key }[] = [
  { key: 'weight', label: 'progress.weight' },
  { key: 'adherence', label: 'progress.adherence' },
  { key: 'performance', label: 'progress.performance' },
  { key: 'energy', label: 'progress.energy' },
];

function isoDate(date: Date): string {
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');

  return `${date.getFullYear()}-${month}-${day}`;
}

function parseDate(iso: string): Date {
  const [year, month, day] = iso.slice(0, 10).split('-').map(Number);

  return new Date(year, month - 1, day);
}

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
    fromDate: longDate(parseDate(first.date)),
    to: format(last.value),
    toDate: longDate(parseDate(last.date)),
  });
}

export default function Progress() {
  const c = useColors();
  const router = useRouter();

  const [range, setRange] = useState<(typeof RANGES)[number]>(12);
  const [measurements, setMeasurements] = useState<measurementsApi.Measurement[]>([]);
  const [series, setSeries] = useState<measurementsApi.ProgressSeries | null>(null);
  const [goals, setGoals] = useState<goalsApi.Goal[]>([]);
  const [loading, setLoading] = useState(true);

  const [formOpen, setFormOpen] = useState(false);
  const [weight, setWeight] = useState('');
  const [bodyFatPct, setBodyFatPct] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    const from = new Date();
    from.setDate(from.getDate() - range * 7);
    const [ms, s, gs] = await Promise.all([
      // A failed refresh keeps what was on screen.
      measurementsApi.listMeasurements().catch(() => null),
      measurementsApi.getProgress({ from: isoDate(from) }).catch(() => null),
      goalsApi.listGoals().catch(() => null),
    ]);
    if (ms) setMeasurements(ms);
    if (s) setSeries(s);
    if (gs) setGoals(gs);
    setLoading(false);
  }, [range]);

  // On every focus: compliance changes when something is marked done in the
  // plan, and the tab stays mounted.
  useFocusEffect(useCallback(() => { load(); }, [load]));

  const parsedWeight = Number(weight.replace(',', '.'));

  const submit = async () => {
    if (!Number.isFinite(parsedWeight) || parsedWeight <= 0 || parsedWeight > 400 || submitting) return;
    setSubmitting(true);
    setError(null);
    try {
      const input: measurementsApi.MeasurementInput = {
        date: isoDate(new Date()),
        weight: parsedWeight,
      };
      if (bodyFatPct) input.body_fat_pct = Number(bodyFatPct.replace(',', '.'));

      await measurementsApi.createMeasurement(input);
      await load();
      closeForm();
    } catch {
      setError(t('progress.saveError'));
    } finally {
      setSubmitting(false);
    }
  };

  const openForm = () => {
    setError(null);
    setFormOpen(true);
  };

  const closeForm = () => {
    setWeight('');
    setBodyFatPct('');
    setError(null);
    setFormOpen(false);
  };

  // Root tab: common header without «back» (C19), also while loading.
  const header = <ScreenHeader title={t('progress.title')} showBack={false} />;

  if (loading) {
    return (
      <View style={[styles.screen, { backgroundColor: c.background }]}>
        {header}
        <View style={styles.center}>
          <ActivityIndicator color={c.green} />
        </View>
      </View>
    );
  }

  const weightPoints = series?.weight ?? [];
  const lastWeight = weightPoints[weightPoints.length - 1] ?? null;
  const previousWeight = weightPoints[weightPoints.length - 2] ?? null;
  const delta = lastWeight && previousWeight ? lastWeight.value - previousWeight.value : null;
  // The soonest active goal wins; the list is not guaranteed to be sorted.
  const todayIso = isoDate(new Date());
  const goal =
    [...goals]
      .filter((item) => item.status === 'active' && item.target_date >= todayIso)
      .sort((a, b) => a.target_date.localeCompare(b.target_date))[0] ?? null;

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      {header}
      <ScrollView contentContainerStyle={styles.container}>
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

        {!measurements.length ? (
          <Card title={t('progress.emptyTitle')}>
            <Text style={[styles.muted, { color: c.inkMuted }]}>{t('progress.emptyBody')}</Text>
          </Card>
        ) : (
          <Card>
            <Text style={[styles.eyebrow, { color: c.inkMuted }]}>{t('progress.weight')}</Text>
            <View style={styles.metricRow}>
              <Text style={[styles.metric, { color: c.ink }]} numberOfLines={1}>
                {lastWeight ? formatWeight(lastWeight.value) : '—'}
                {/* Non-breaking space: the unit never leaves its number. */}
                <Text style={[styles.unit, { color: c.inkMuted }]}>{'\u00a0'}{t('progress.kg')}</Text>
              </Text>
              {delta !== null && Math.abs(delta) >= 0.05 && (
                <Chip
                  label={t('progress.delta', {
                    delta: `${delta > 0 ? '+' : ''}${formatWeight(delta)}`,
                  })}
                />
              )}
            </View>
            {lastWeight && (
              <Text style={[styles.muted, { color: c.inkMuted }]}>
                {t('progress.lastMeasure', { date: longDate(parseDate(lastWeight.date)) })}
              </Text>
            )}
          </Card>
        )}

        <Button label={t('progress.register')} onPress={openForm} fullWidth />

        {goal ? (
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
                {t('progress.goalDate', { date: longDate(parseDate(goal.target_date)) })}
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
        ) : (
          <Card title={t('progress.noGoalTitle')}>
            <Text style={[styles.muted, { color: c.inkMuted }]}>{t('progress.noGoalBody')}</Text>
            <Button label={t('progress.noGoalAction')} onPress={() => router.push('/(app)/goal')} fullWidth />
          </Card>
        )}

        <ComplianceBlocks compliance={series?.compliance} />

        {SERIES.map((item) => {
          const points = series?.[item.key] ?? [];
          const label = t(item.label);
          const format = (value: number) =>
            item.key === 'weight' ? `${formatWeight(value)} ${t('progress.kg')}` : t('progress.score', { value: formatNumber(value) });

          return (
            <Card key={item.key} title={label}>
              <View
                accessible
                accessibilityRole="image"
                accessibilityLabel={describeSeries(label, points, format)}
              >
                <View accessibilityElementsHidden importantForAccessibility="no-hide-descendants">
                  <LineChart data={points} color={c.green} height={110} />
                </View>
              </View>
            </Card>
          );
        })}
      </ScrollView>

      <Modal visible={formOpen} transparent animationType="slide" onRequestClose={closeForm}>
        <KeyboardAvoidingView
          style={styles.modal}
          behavior={Platform.OS === 'ios' ? 'padding' : undefined}
        >
          <Pressable
            style={styles.backdrop}
            onPress={closeForm}
            accessibilityRole="button"
            accessibilityLabel={t('common.cancel')}
          />
          <ScrollView
            style={[styles.sheet, { backgroundColor: c.background }]}
            accessibilityViewIsModal
            contentContainerStyle={styles.sheetContent}
            keyboardShouldPersistTaps="handled"
            keyboardDismissMode="interactive"
            automaticallyAdjustKeyboardInsets
          >
          <Text style={[styles.sheetTitle, { color: c.ink }]}>{t('progress.measureTitle')}</Text>
          <Field
            label={t('progress.weightLabel')}
            keyboardType="decimal-pad"
            value={weight}
            onChangeText={setWeight}
          />
          <Field
            label={t('progress.bodyFatLabel')}
            keyboardType="decimal-pad"
            value={bodyFatPct}
            onChangeText={setBodyFatPct}
          />
          {error && <Text style={[styles.error, { color: c.danger }]}>{error}</Text>}
          <Button
            label={t('progress.saveMeasure')}
            onPress={submit}
            loading={submitting}
            disabled={!Number.isFinite(parsedWeight) || parsedWeight <= 0 || parsedWeight > 400}
            fullWidth
          />
          <Button
            label={t('common.cancel')}
            variant="tertiary"
            onPress={closeForm}
            fullWidth
          />
          </ScrollView>
        </KeyboardAvoidingView>
      </Modal>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  container: { padding: Spacing.three, gap: Spacing.three, paddingBottom: Spacing.five },
  ranges: { flexDirection: 'row', gap: Spacing.one, flexWrap: 'wrap' },
  muted: Type.secondary,
  eyebrow: { ...Type.secondaryStrong, textTransform: 'uppercase', letterSpacing: 1 },
  metricRow: { flexDirection: 'row', flexWrap: 'wrap', alignItems: 'center', gap: Spacing.two },
  metric: Type.metric,
  unit: Type.subtitle,
  bodyStrong: Type.bodyStrong,
  goalBody: { borderBottomLeftRadius: Radius.lg, borderBottomRightRadius: Radius.lg, padding: Spacing.three, gap: Spacing.half },
  backdrop: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    bottom: 0,
    backgroundColor: 'rgba(12, 26, 18, 0.35)',
  },
  modal: { flex: 1, justifyContent: 'flex-end' },
  sheet: {
    // Modals render outside the root width cap on web.
    width: '100%',
    maxWidth: AppMaxWidth,
    alignSelf: 'center',
    maxHeight: '85%',
    borderTopLeftRadius: Radius.lg,
    borderTopRightRadius: Radius.lg,
  },
  sheetContent: { padding: Spacing.three, paddingBottom: Spacing.five, gap: Spacing.two },
  sheetTitle: Type.subtitle,
  error: Type.secondaryStrong,
});
