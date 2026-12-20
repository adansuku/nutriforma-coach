import { useFocusEffect, useRouter } from 'expo-router';
import { useCallback, useEffect, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import * as checkinsApi from '@/api/checkins';
import * as plansApi from '@/api/plans';
import { Button } from '@/components/ui/button';
import { Chip } from '@/components/ui/chip';
import { Field } from '@/components/ui/field';
import { ScaleOption } from '@/components/ui/scale-option';
import { ScreenHeader } from '@/components/ui/screen-header';
import { StepBar } from '@/components/ui/step-bar';
import { Brand, Radius, Spacing, Type } from '@/constants/theme';
import type { Option } from '@/constants/profile-options';
import { needsClinicalDisclaimer } from '@/features/checkin/clinical';
import { formatKcalPercent, formatVolumePercent, formatWeight } from '@/features/checkin/format';
import {
  ADHERENCE_OPTIONS,
  DIGEST_BLOATING_OPTIONS,
  DIGEST_TRANSIT_OPTIONS,
  ENERGY_OPTIONS,
  HUNGER_OPTIONS,
  SLEEP_OPTIONS,
} from '@/features/checkin/scale-labels';
import { ReviewCard } from '@/features/checkin/review-card';
import { formatNumber } from '@/features/hoy/hoy';
import { t, type Key } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

type Scale = 'energy' | 'hunger' | 'sleep' | 'adherence';

type StepKey = 'weight' | Scale | 'workouts' | 'digest';

type FormState = Partial<Record<Scale, string>> & {
  weight: string;
  workouts_done: string;
  digest_bloating: string;
  digest_transit: string;
};

const EMPTY_FORM: FormState = {
  weight: '',
  workouts_done: '',
  digest_bloating: '',
  digest_transit: '',
};

// Six documented questions (canvas §6); the digestive block is the optional
// seventh step and is not counted in the progress bar.
const STEPS: { key: StepKey; title: Key; options?: Option[] }[] = [
  { key: 'weight', title: 'checkin.weightTitle' },
  { key: 'adherence', title: 'checkin.adherenceTitle', options: ADHERENCE_OPTIONS },
  { key: 'workouts', title: 'checkin.workoutsTitle' },
  { key: 'energy', title: 'checkin.energyTitle', options: ENERGY_OPTIONS },
  { key: 'hunger', title: 'checkin.hungerTitle', options: HUNGER_OPTIONS },
  { key: 'sleep', title: 'checkin.sleepTitle', options: SLEEP_OPTIONS },
];

const DIGEST_STEP = STEPS.length;

function scaleKey(key: StepKey): Scale | null {
  return key === 'adherence' || key === 'energy' || key === 'hunger' || key === 'sleep' ? key : null;
}
const TOTAL_STEPS = STEPS.length;

export default function Checkin() {
  const c = useColors();

  const [loading, setLoading] = useState(true);
  const [prepare, setPrepare] = useState<checkinsApi.CheckinPrepare | null>(null);
  const [existingCheckin, setExistingCheckin] = useState<checkinsApi.Checkin | null>(null);
  const [existingAdjustment, setExistingAdjustment] = useState<checkinsApi.Adjustment | null>(null);
  const [nutritionPlan, setNutritionPlan] = useState<plansApi.NutritionPlan | null>(null);

  const [form, setForm] = useState<FormState>(EMPTY_FORM);
  const [step, setStep] = useState(0);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [result, setResult] = useState<checkinsApi.CheckinResult | null>(null);
  const [latestCheckin, setLatestCheckin] = useState<checkinsApi.Checkin | null>(null);

  const load = useCallback(async () => {
    const [prep, checkins, adjustments, nutrition] = await Promise.all([
      checkinsApi.prepareCheckin(),
      checkinsApi.listCheckins(),
      checkinsApi.listAdjustments(),
      plansApi.latestNutritionPlan().catch(() => null),
    ]);
    setPrepare(prep);
    setNutritionPlan(nutrition);
    setLatestCheckin(checkins[0] ?? null);

    const already = checkins.find((ck) => ck.week === prep.week) ?? null;
    setExistingCheckin(already);
    if (already) {
      setExistingAdjustment(adjustments.find((a) => a.checkin_id === already.id) ?? null);
    }
    if (prep.weight != null) {
      setForm((f) => ({ ...f, weight: String(prep.weight) }));
    }
    // Workouts marked as done in the app pre-fill the answer (NUTRI-024).
    if (typeof prep.workouts_done === 'number') {
      setForm((f) => ({ ...f, workouts_done: String(prep.workouts_done) }));
    }
    setLoading(false);
  }, []);

  // Fetch on mount. All setState calls in `load` run after an await (never
  // synchronously in the effect body), so this is a safe data-fetch effect.
  // eslint-disable-next-line react-hooks/set-state-in-effect
  useEffect(() => { load(); }, [load]);

  // The tab stays mounted: pick up the coach's decision when coming back.
  useFocusEffect(
    useCallback(() => {
      checkinsApi
        .listCheckins()
        .then((list) => setLatestCheckin(list?.[0] ?? null))
        .catch(() => {});
    }, []),
  );

  const setScale = (scale: Scale) => (value: string) => setForm((f) => ({ ...f, [scale]: value }));

  const weight = form.weight ? Number(form.weight) : null;
  const weightValid = weight !== null && Number.isFinite(weight) && weight >= 30 && weight <= 300;
  const planned = prepare?.workouts_planned ?? 0;
  const markedWorkouts = typeof prepare?.workouts_done === 'number' ? prepare.workouts_done : null;
  // Always offer the pre-filled value, even above the usual range.
  const workoutChoices = Array.from(
    { length: Math.max(planned + 2, 7, (markedWorkouts ?? 0) + 1) },
    (_, index) => index,
  );

  const canContinue = (() => {
    if (step === DIGEST_STEP) return true;
    const active = STEPS[step];
    if (active.key === 'weight') return weightValid;
    if (active.key === 'workouts') return form.workouts_done !== '';
    const key = scaleKey(active.key);

    return key ? Boolean(form[key]) : false;
  })();

  const adjustWeight = (delta: number) => {
    const base = weight ?? 70;
    const next = Math.min(300, Math.max(30, Math.round((base + delta) * 10) / 10));
    setForm((f) => ({ ...f, weight: String(next) }));
  };

  const submit = async (override?: Partial<FormState>) => {
    if (!prepare || submitting) return;
    const data = { ...form, ...override };
    setSubmitting(true);
    setError(null);
    try {
      const input: checkinsApi.CheckinInput = { week: prepare.week };
      if (data.weight) input.weight = Number(data.weight);
      if (data.energy) input.energy = Number(data.energy);
      if (data.hunger) input.hunger = Number(data.hunger);
      if (data.sleep) input.sleep = Number(data.sleep);
      if (data.adherence) input.adherence = Number(data.adherence);
      if (data.workouts_done !== '') input.workouts_done = Number(data.workouts_done);
      if (data.digest_bloating !== '') input.digest_bloating = Number(data.digest_bloating);
      if (data.digest_transit !== '') input.digest_transit = Number(data.digest_transit);

      const created = await checkinsApi.createCheckin(input);
      setResult(created);
    } catch {
      setError(t('checkin.error'));
    } finally {
      setSubmitting(false);
    }
  };

  if (loading) {
    return (
      <View style={[styles.screen, { backgroundColor: c.background }]}>
        <ScreenHeader title={t('checkin.title')} showBack={false} />
        <View style={styles.center}>
          <ActivityIndicator color={Brand.green} />
        </View>
      </View>
    );
  }

  const outcome = result ?? (existingCheckin ? { checkin: existingCheckin, adjustment: existingAdjustment } : null);

  if (outcome) {
    // The refetched list is fresher than what was loaded or returned on submit,
    // also when it no longer has a review (the athlete left the coach).
    const review =
      latestCheckin?.id === outcome.checkin.id
        ? (latestCheckin.review ?? null)
        : (result?.review ?? existingCheckin?.review ?? null);

    return <Result outcome={outcome} review={review} nutritionPlan={nutritionPlan} />;
  }

  const current = step < DIGEST_STEP ? STEPS[step] : null;
  const showFormDisclaimer = needsClinicalDisclaimer({
    digestBloating: form.digest_bloating !== '' ? Number(form.digest_bloating) : null,
    digestTransit: form.digest_transit !== '' ? Number(form.digest_transit) : null,
  });

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      {/* Root tab (C7): no back arrow; «Atrás» between steps stays in the flow. */}
      <ScreenHeader title={t('checkin.title')} showBack={false} />
      <ScrollView contentContainerStyle={styles.container} keyboardShouldPersistTaps="handled">
        {step < DIGEST_STEP ? (
          <>
            <StepBar steps={TOTAL_STEPS} current={step + 1} />
            <Text style={[styles.stepCount, { color: c.inkMuted }]}>
              {t('checkin.question', { current: step + 1, total: TOTAL_STEPS })}
            </Text>
            <Text style={[styles.question, { color: c.ink }]}>
              {current ? t(current.title) : ''}
            </Text>
          </>
        ) : (
          <>
            <Text style={[styles.eyebrow, { color: c.inkMuted }]}>{t('checkin.optionalStep')}</Text>
            <Text style={[styles.question, { color: c.ink }]}>{t('checkin.digestTitle')}</Text>
            <Text style={[styles.muted, { color: c.inkMuted }]}>{t('checkin.digestBody')}</Text>
          </>
        )}

        {current?.key === 'weight' && (
          <View style={styles.block}>
            {!weightValid ? (
              <Field
                label={t('checkin.weightLabel')}
                keyboardType="numeric"
                value={form.weight}
                onChangeText={(value) => setForm((f) => ({ ...f, weight: value.replace(',', '.') }))}
              />
            ) : (
              <View style={styles.weightRow}>
                <Pressable
                  onPress={() => adjustWeight(-0.1)}
                  accessibilityRole="button"
                  accessibilityLabel={t('checkin.weightLess')}
                  style={[styles.weightButton, { backgroundColor: c.surface, borderColor: c.border }]}
                >
                  <Text style={[styles.weightSign, { color: c.ink }]}>−</Text>
                </Pressable>
                <View style={styles.weightValue}>
                  <Text style={[styles.weightNumber, { color: c.ink }]}>{formatWeight(weight)}</Text>
                  <Text style={[styles.muted, { color: c.inkMuted }]}>{t('checkin.kg')}</Text>
                </View>
                <Pressable
                  onPress={() => adjustWeight(0.1)}
                  accessibilityRole="button"
                  accessibilityLabel={t('checkin.weightMore')}
                  style={[styles.weightButton, { backgroundColor: c.surface, borderColor: c.border }]}
                >
                  <Text style={[styles.weightSign, { color: c.ink }]}>+</Text>
                </Pressable>
              </View>
            )}
            {form.weight !== '' && !weightValid && (
              <Text style={[styles.muted, { color: c.danger }]}>{t('checkin.weightRange')}</Text>
            )}
            {prepare?.weight != null && (
              <Text style={[styles.muted, { color: c.inkMuted }]}>
                {t('checkin.weightHint', { weight: formatWeight(prepare.weight) })}
              </Text>
            )}
          </View>
        )}

        {current?.options && (
          <View style={styles.block}>
            {current.options.map((option, index) => (
              <ScaleOption
                key={option.value}
                label={option.label}
                level={index + 1}
                levels={current.options!.length}
                selected={scaleKey(current!.key) ? form[scaleKey(current!.key)!] === option.value : false}
                onPress={() => {
                  const key = scaleKey(current!.key);
                  if (key) setScale(key)(option.value);
                }}
              />
            ))}
          </View>
        )}

        {current?.key === 'workouts' && (
          <View style={styles.block}>
            <Text style={[styles.muted, { color: c.inkMuted }]}>
              {t('checkin.workoutsHint', { count: planned })}
            </Text>
            {markedWorkouts !== null && (
              <Text style={[styles.muted, { color: c.inkMuted }]}>
                {t('checkin.workoutsMarked', { count: markedWorkouts })}
              </Text>
            )}
            <View style={styles.chips}>
              {workoutChoices.map((count) => (
                <Chip
                  key={count}
                  label={String(count)}
                  selected={form.workouts_done === String(count)}
                  onPress={() => setForm((f) => ({ ...f, workouts_done: String(count) }))}
                />
              ))}
            </View>
          </View>
        )}

        {step === DIGEST_STEP && (
          <View style={styles.block}>
            <Text style={[styles.label, { color: c.ink }]}>{t('checkin.bloating')}</Text>
            {DIGEST_BLOATING_OPTIONS.map((option, index) => (
              <ScaleOption
                key={option.value}
                label={option.label}
                level={index + 1}
                levels={DIGEST_BLOATING_OPTIONS.length}
                selected={form.digest_bloating === option.value}
                onPress={() => setForm((f) => ({ ...f, digest_bloating: option.value }))}
              />
            ))}

            <Text style={[styles.label, { color: c.ink }]}>{t('checkin.transit')}</Text>
            {DIGEST_TRANSIT_OPTIONS.map((option, index) => (
              <ScaleOption
                key={option.value}
                label={option.label}
                level={index + 1}
                levels={DIGEST_TRANSIT_OPTIONS.length}
                selected={form.digest_transit === option.value}
                onPress={() => setForm((f) => ({ ...f, digest_transit: option.value }))}
              />
            ))}

            {showFormDisclaimer && (
              <Text style={[styles.disclaimer, { color: c.inkMuted }]}>{t('checkin.clinicalDisclaimer')}</Text>
            )}
          </View>
        )}

        {error && <Text style={[styles.error, { color: c.danger }]}>{error}</Text>}

        <View style={styles.actions}>
          {step === DIGEST_STEP ? (
            <>
              <Button
                label={t('checkin.submit')}
                onPress={submit}
                loading={submitting}
                disabled={form.digest_bloating === '' && form.digest_transit === ''}
                fullWidth
              />
              <Button
                label={t('checkin.skip')}
                variant="tertiary"
                onPress={() => submit({ digest_bloating: '', digest_transit: '' })}
                disabled={submitting}
                fullWidth
              />
            </>
          ) : (
            <Button
              label={t('checkin.next')}
              onPress={() => setStep((value) => value + 1)}
              disabled={!canContinue}
              fullWidth
            />
          )}
          {step > 0 && (
            <Button
              label={t('checkin.back')}
              variant="tertiary"
              onPress={() => setStep((value) => value - 1)}
              disabled={submitting}
              fullWidth
            />
          )}
        </View>

        {/* The last coach review goes below question 1 and its buttons (C8):
            the question stays the one decision on screen. */}
        {step === 0 && latestCheckin?.review && (
          <ReviewCard review={latestCheckin.review} week={latestCheckin.week} />
        )}
      </ScrollView>
    </View>
  );
}

type Outcome = { checkin: checkinsApi.Checkin; adjustment: checkinsApi.Adjustment | null };

function Result({
  outcome,
  review,
  nutritionPlan,
}: {
  outcome: Outcome;
  review: checkinsApi.CheckinReview | null;
  nutritionPlan: plansApi.NutritionPlan | null;
}) {
  const c = useColors();
  const router = useRouter();
  const { adjustment } = outcome;

  // The API only exposes deltas. Kcal can be turned into before → after with
  // the current target; there is no volume baseline, so it stays a percentage.
  const beforeKcal = nutritionPlan?.target_kcal ?? null;
  const afterKcal =
    beforeKcal !== null && adjustment?.delta_kcal != null
      ? Math.round(beforeKcal * (1 + adjustment.delta_kcal / 100))
      : null;

  const showDisclaimer = needsClinicalDisclaimer({
    digestBloating: outcome.checkin.digest_bloating,
    digestTransit: outcome.checkin.digest_transit,
    rule: adjustment?.rule,
  });

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t(review ? 'checkin.title' : 'checkin.resultTitle')} showBack={false} />
      <ScrollView contentContainerStyle={styles.container}>
        <Text style={[styles.eyebrow, { color: c.greenText }]}>
          {t('checkin.weekDone', { week: outcome.checkin.week })}
        </Text>

        {review ? (
          <ReviewCard review={review} />
        ) : adjustment ? (
          <View style={[styles.card, { backgroundColor: c.surface }]}>
            {adjustment.notes ? (
              <Text style={[styles.notes, { color: c.ink }]}>{adjustment.notes}</Text>
            ) : null}

            <View style={styles.macros}>
              {adjustment.delta_kcal != null && adjustment.delta_kcal !== 0 && (
                <View style={[styles.macro, { backgroundColor: c.background }]}>
                  <Text style={[styles.macroLabel, { color: c.inkMuted }]}>{t('checkin.kcal')}</Text>
                  <Text style={[styles.macroValue, { color: c.ink }]}>
                    {beforeKcal !== null && afterKcal !== null
                      ? `${formatNumber(beforeKcal)} → ${formatNumber(afterKcal)} ${t('common.kcal')}`
                      : formatKcalPercent(adjustment.delta_kcal)}
                  </Text>
                </View>
              )}
              {adjustment.delta_volume != null && adjustment.delta_volume !== 0 && (
                <View style={[styles.macro, { backgroundColor: c.background }]}>
                  <Text style={[styles.macroLabel, { color: c.inkMuted }]}>{t('checkin.volume')}</Text>
                  <Text style={[styles.macroValue, { color: c.ink }]}>
                    {formatVolumePercent(adjustment.delta_volume)}
                  </Text>
                </View>
              )}
            </View>
          </View>
        ) : (
          <View style={[styles.card, { backgroundColor: c.surface }]}>
            <Text style={[styles.question, { color: c.greenText }]}>{t('checkin.noAdjustTitle')}</Text>
            <Text style={[styles.muted, { color: c.inkMuted }]}>{t('checkin.noAdjustBody')}</Text>
          </View>
        )}

        {showDisclaimer && (
          <Text style={[styles.disclaimer, { color: c.inkMuted }]}>{t('checkin.clinicalDisclaimer')}</Text>
        )}

        {/* The result is an end point (C6): a way back to the day. */}
        <Button label={t('checkin.backToToday')} onPress={() => router.push('/(app)/plan')} fullWidth />
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  container: { padding: Spacing.three, paddingTop: Spacing.two, gap: Spacing.three, paddingBottom: Spacing.five },
  stepCount: Type.secondary,
  eyebrow: { ...Type.secondaryStrong, textTransform: 'uppercase', letterSpacing: 1 },
  question: Type.subtitle,
  muted: Type.secondary,
  notes: Type.body,
  label: Type.bodyStrong,
  block: { gap: Spacing.two, marginTop: Spacing.one },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.one },
  weightRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: Spacing.four },
  weightButton: {
    width: 64,
    height: 64,
    borderRadius: Radius.pill,
    borderWidth: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  weightSign: { fontSize: 32, fontWeight: '600' },
  weightValue: { alignItems: 'center', minWidth: 120 },
  weightNumber: { fontSize: 48, fontWeight: '700' },
  actions: { gap: Spacing.two, marginTop: Spacing.three },
  card: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  macros: { flexDirection: 'row', gap: Spacing.two, flexWrap: 'wrap' },
  macro: { flexGrow: 1, minWidth: 140, borderRadius: Radius.sm, padding: Spacing.two, gap: Spacing.half },
  macroLabel: { ...Type.secondaryStrong, textTransform: 'uppercase', letterSpacing: 0.5 },
  macroValue: Type.bodyStrong,
  disclaimer: { ...Type.secondary, fontStyle: 'italic' },
  error: Type.secondaryStrong,
});
