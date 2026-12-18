import { useCallback, useEffect, useMemo, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import * as goalsApi from '@/api/goals';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { OptionGroup } from '@/components/ui/option-group';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { StepBar } from '@/components/ui/step-bar';
import { LEVEL } from '@/constants/profile-options';
import { Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { useGoBack } from '@/hooks/use-go-back';
import { t, type Key } from '@/i18n';
import { goalEventLabel } from '@/features/progress/labels';
import { checkDate, formatDisplayDate, parseDisplayDate, todayIso } from './dates';

const EVENT_OPTIONS = ['5k', '10k', 'half_marathon', 'marathon'].map((value) => ({
  value,
  label: goalEventLabel(value),
}));

const STEPS = ['event', 'date', 'level', 'confirm'] as const;
type StepKey = (typeof STEPS)[number];

const TITLES: Record<StepKey, Key> = {
  event: 'goal.eventTitle',
  date: 'goal.dateTitle',
  level: 'goal.levelTitle',
  confirm: 'goal.confirmTitle',
};

function levelLabel(value: string | null) {
  return LEVEL.find((o) => o.value === value)?.label ?? '';
}

// One question per screen: event -> date -> starting level -> confirm. With an
// existing goal it opens pre-filled and saves with PATCH.
export function GoalScreen() {
  const c = useColors();
  const goBack = useGoBack('/(app)/progress');

  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState(false);
  const [existing, setExisting] = useState<goalsApi.Goal | null>(null);

  const [step, setStep] = useState(0);
  const [eventType, setEventType] = useState<string | null>(null);
  const [dateText, setDateText] = useState('');
  const [level, setLevel] = useState<string | null>(null);

  const [saving, setSaving] = useState(false);
  const [saved, setSaved] = useState<goalsApi.Goal | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [confirmingDelete, setConfirmingDelete] = useState(false);
  const [deleting, setDeleting] = useState(false);

  const load = useCallback(async () => {
    setLoadError(false);
    try {
      const goals = await goalsApi.listGoals();
      // Same rule as Progress: the soonest active goal that is still ahead.
      const today = todayIso();
      const current =
        [...goals]
          .filter((g) => g.status === 'active' && g.target_date >= today)
          .sort((a, b) => a.target_date.localeCompare(b.target_date))[0] ?? null;
      if (current) {
        setExisting(current);
        setEventType(current.event_type);
        setDateText(formatDisplayDate(current.target_date));
        setLevel(current.starting_level);
      }
    } catch {
      setLoadError(true);
    } finally {
      setLoading(false);
    }
  }, []);

  // eslint-disable-next-line react-hooks/set-state-in-effect
  useEffect(() => { load(); }, [load]);

  const dateCheck = useMemo(() => (dateText ? checkDate(dateText) : null), [dateText]);
  const dateError =
    dateCheck === 'invalid' ? t('goal.dateInvalid') : dateCheck === 'past' ? t('goal.datePast') : null;

  const key = STEPS[step];
  const valid =
    key === 'event' ? Boolean(eventType) : key === 'date' ? dateCheck === 'ok' : key === 'level' ? Boolean(level) : true;

  const save = async () => {
    const iso = parseDisplayDate(dateText);
    if (!eventType || !iso || !level || saving) return;
    setSaving(true);
    setError(null);
    const input = { event_type: eventType, target_date: iso, starting_level: level };
    try {
      const goal = existing ? await goalsApi.updateGoal(existing.id, input) : await goalsApi.createGoal(input);
      setExisting(goal);
      setSaved(goal);
    } catch {
      setError(t('goal.saveError'));
    } finally {
      setSaving(false);
    }
  };

  const remove = async () => {
    if (!existing || deleting) return;
    setDeleting(true);
    setError(null);
    try {
      await goalsApi.deleteGoal(existing.id);
      goBack();
    } catch {
      setError(t('goal.deleteError'));
      setConfirmingDelete(false);
    } finally {
      setDeleting(false);
    }
  };

  const changeDate = () => {
    setSaved(null);
    setStep(STEPS.indexOf('date'));
  };

  if (loading) {
    return (
      <View style={[styles.center, { backgroundColor: c.background }]}>
        <ActivityIndicator color={c.green} />
      </View>
    );
  }

  if (loadError) {
    return (
      <View style={[styles.center, styles.centerPadded, { backgroundColor: c.background }]}>
        <Text style={[styles.question, { color: c.ink }]}>{t('goal.loadError')}</Text>
        <Button label={t('goal.retry')} onPress={() => { setLoading(true); load(); }} />
      </View>
    );
  }

  if (saved) {
    const warning = saved.viability.status === 'warning' ? saved.viability.message : null;

    return (
      <View style={[styles.screen, { backgroundColor: c.background }]}>
        <ScreenHeader title={t('pagetitle.goal')} onBack={goBack} />
        <ScrollView contentContainerStyle={styles.body}>
          <Reveal style={styles.stack}>
            <Text accessibilityRole="header" style={[styles.question, { color: c.ink }]}>
              {t('goal.savedTitle')}
            </Text>
            <Text style={[styles.help, { color: c.inkMuted }]}>{t('goal.savedBody')}</Text>
            {warning ? (
              <View
                accessibilityLiveRegion="polite"
                style={[styles.warning, { backgroundColor: c.surface, borderColor: c.border }]}
              >
                <Text style={[styles.warningTitle, { color: c.ink }]}>{t('goal.warningTitle')}</Text>
                <Text style={[styles.help, { color: c.ink }]}>{warning}</Text>
                <Button label={t('goal.changeDate')} variant="secondary" onPress={changeDate} fullWidth />
              </View>
            ) : null}
          </Reveal>
        </ScrollView>
        <View style={styles.footer}>
          <View style={{ flex: 1 }}>
            <Button label={t('goal.done')} onPress={goBack} />
          </View>
        </View>
      </View>
    );
  }

  const isLast = step === STEPS.length - 1;

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('pagetitle.goal')} onBack={goBack} />
      <View style={styles.progressWrap}>
        <StepBar steps={STEPS.length} current={step + 1} />
        <Text style={[styles.help, { color: c.inkMuted }]}>
          {t('goal.step', { current: step + 1, total: STEPS.length })}
        </Text>
      </View>

      <ScrollView contentContainerStyle={styles.body} keyboardShouldPersistTaps="handled">
        <Text accessibilityRole="header" style={[styles.question, { color: c.ink }]}>
          {t(TITLES[key])}
        </Text>

        {key === 'event' && (
          <OptionGroup
            label={t(TITLES.event)}
            options={EVENT_OPTIONS}
            value={eventType}
            onChange={setEventType}
            hideLabel
          />
        )}

        {key === 'date' && (
          <View style={styles.stack}>
            <Field
              label={t('goal.dateLabel')}
              value={dateText}
              onChangeText={setDateText}
              keyboardType="numbers-and-punctuation"
              placeholder="15/06/2027"
              autoCapitalize="none"
              error={dateError}
            />
            <Text style={[styles.help, { color: c.inkMuted }]}>{t('goal.dateHelp')}</Text>
          </View>
        )}

        {key === 'level' && (
          <OptionGroup label={t(TITLES.level)} options={LEVEL} value={level} onChange={setLevel} hideLabel />
        )}

        {key === 'confirm' && (
          <View style={styles.stack}>
            <View style={[styles.summary, { backgroundColor: c.surface }]}>
              <SummaryRow label={t('goal.summaryEvent')} value={goalEventLabel(eventType ?? '')} />
              <SummaryRow label={t('goal.summaryDate')} value={dateText} />
              <SummaryRow label={t('goal.summaryLevel')} value={levelLabel(level)} />
            </View>
            {error ? (
              <Text accessibilityLiveRegion="polite" style={[styles.help, { color: c.danger }]}>
                {error}
              </Text>
            ) : null}
            {existing && !confirmingDelete && (
              <Button label={t('goal.delete')} variant="tertiary" onPress={() => setConfirmingDelete(true)} fullWidth />
            )}
            {existing && confirmingDelete && (
              <Reveal style={[styles.warning, { backgroundColor: c.surface, borderColor: c.danger }]}>
                <Text accessibilityLiveRegion="polite" style={[styles.warningTitle, { color: c.ink }]}>
                  {t('goal.deleteTitle')}
                </Text>
                <Text style={[styles.help, { color: c.inkMuted }]}>{t('goal.deleteBody')}</Text>
                <Button label={t('goal.deleteConfirm')} onPress={remove} loading={deleting} fullWidth />
                <Button
                  label={t('common.cancel')}
                  variant="tertiary"
                  onPress={() => setConfirmingDelete(false)}
                  fullWidth
                />
              </Reveal>
            )}
          </View>
        )}
      </ScrollView>

      <View style={styles.footer}>
        {step > 0 && <Button label={t('goal.back')} variant="tertiary" onPress={() => setStep(step - 1)} />}
        <View style={{ flex: 1 }}>
          <Button
            label={isLast ? t('goal.save') : t('goal.next')}
            onPress={() => (isLast ? save() : setStep(step + 1))}
            disabled={!valid}
            loading={isLast && saving}
          />
        </View>
      </View>
    </View>
  );
}

function SummaryRow({ label, value }: { label: string; value: string }) {
  const c = useColors();

  return (
    <View style={styles.summaryRow} accessible accessibilityLabel={`${label}: ${value}`}>
      <Text style={[styles.help, { color: c.inkMuted }]}>{label}</Text>
      <Text style={[styles.value, { color: c.ink }]}>{value}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  centerPadded: { padding: Spacing.three, gap: Spacing.two },
  progressWrap: { paddingHorizontal: Spacing.three, gap: Spacing.one },
  body: { padding: Spacing.three, gap: Spacing.two },
  stack: { gap: Spacing.two },
  question: Type.subtitle,
  help: Type.secondary,
  value: Type.bodyStrong,
  warning: { borderWidth: 1, borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  warningTitle: Type.bodyStrong,
  summary: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  summaryRow: { gap: Spacing.half, minHeight: TouchTarget - 16 },
  footer: { flexDirection: 'row', gap: Spacing.two, padding: Spacing.three, alignItems: 'center' },
});
