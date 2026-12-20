import { useCallback, useMemo, useRef, useState } from 'react';
import { useFocusEffect } from 'expo-router';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import * as goalsApi from '@/api/goals';
import { getProfile } from '@/api/profile';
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

const RACES = ['5k', '10k', 'half_marathon', 'marathon'];
const COMPETITION = 'competition';
const RUNNING_SPORTS = ['trail', 'road'];
/** The sport only sorts the options: a slow profile never holds the screen longer. */
const SPORT_WAIT_MS = 1500;

// Athletes of other sports find their option first; unknown sport keeps it last.
function eventOptions(sport: string | null) {
  const competitionFirst = sport !== null && !RUNNING_SPORTS.includes(sport);
  const values = competitionFirst ? [COMPETITION, ...RACES] : [...RACES, COMPETITION];

  return values.map((value) => ({ value, label: goalEventLabel(value) }));
}

// Never rejects: null when there is no profile, it fails or it takes too long.
async function loadSport(): Promise<string | null> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  const timeout = new Promise<null>((resolve) => {
    timer = setTimeout(() => resolve(null), SPORT_WAIT_MS);
  });
  try {
    return await Promise.race([getProfile().then((profile) => profile?.sport ?? null), timeout]);
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}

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

// Where a visit starts: the first unanswered question, or the summary.
function firstStep(goal: goalsApi.Goal | null): number {
  if (!goal?.event_type) return STEPS.indexOf('event');
  if (!goal.starting_level) return STEPS.indexOf('level');

  return STEPS.indexOf('confirm');
}

// One question per screen: event -> date -> starting level -> confirm. With an
// existing goal it opens pre-filled on the summary and saves with PATCH.
export function GoalScreen() {
  const c = useColors();
  // Reachable from Perfil and Progreso; it hangs from Perfil (marked tab), so
  // that is where it goes without history.
  const goBack = useGoBack('/(app)/profile');

  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState(false);
  const [existing, setExisting] = useState<goalsApi.Goal | null>(null);
  const [sport, setSport] = useState<string | null>(null);

  const [step, setStep] = useState(0);
  const [eventType, setEventType] = useState<string | null>(null);
  const [dateText, setDateText] = useState('');
  const [level, setLevel] = useState<string | null>(null);

  const [saving, setSaving] = useState(false);
  const [saved, setSaved] = useState<goalsApi.Goal | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [confirmingDelete, setConfirmingDelete] = useState(false);
  const [deleting, setDeleting] = useState(false);

  // Bumped on every load and on leaving, so late responses can be told apart.
  const visit = useRef(0);

  const load = useCallback(async () => {
    const id = ++visit.current;
    setLoading(true);
    setLoadError(false);
    setSaved(null);
    setError(null);
    setConfirmingDelete(false);
    try {
      // Together, so the options are already in their final order when shown.
      const [goals, currentSport] = await Promise.all([goalsApi.listGoals(), loadSport()]);
      if (id !== visit.current) return;
      // Same rule as Progress: the soonest active goal that is still ahead.
      const today = todayIso();
      const current =
        [...goals]
          .filter((g) => g.status === 'active' && g.target_date >= today)
          .sort((a, b) => a.target_date.localeCompare(b.target_date))[0] ?? null;
      setSport(currentSport);
      setExisting(current);
      setEventType(current?.event_type ?? null);
      setDateText(current ? formatDisplayDate(current.target_date) : '');
      setLevel(current?.starting_level ?? null);
      setStep(firstStep(current));
      setLoading(false);
    } catch {
      if (id !== visit.current) return;
      setLoadError(true);
      setLoading(false);
    }
  }, []);

  // The screen stays mounted in the Tabs: every visit starts from the stored
  // goal, never from the last saved notice or a goal that was deleted.
  useFocusEffect(
    useCallback(() => {
      load();

      return () => { visit.current += 1; };
    }, [load]),
  );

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
    const id = visit.current;
    try {
      const goal = existing ? await goalsApi.updateGoal(existing.id, input) : await goalsApi.createGoal(input);
      // Left meanwhile: a reload may have read the goal before this write.
      if (id !== visit.current) {
        await load();
        return;
      }
      setExisting(goal);
      setSaved(goal);
    } catch {
      if (id === visit.current) setError(t('goal.saveError'));
    } finally {
      setSaving(false);
    }
  };

  const remove = async () => {
    if (!existing || deleting) return;
    setDeleting(true);
    setError(null);
    const id = visit.current;
    try {
      await goalsApi.deleteGoal(existing.id);
      if (id === visit.current) goBack();
      else await load();
    } catch {
      if (id !== visit.current) return;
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

  // Loading and error keep the header, so «back» is always there (A7).
  if (loading) {
    return (
      <View style={[styles.screen, { backgroundColor: c.background }]}>
        <ScreenHeader title={t('pagetitle.goal')} onBack={goBack} />
        <View style={styles.center}>
          <ActivityIndicator color={c.green} />
        </View>
      </View>
    );
  }

  if (loadError) {
    return (
      <View style={[styles.screen, { backgroundColor: c.background }]}>
        <ScreenHeader title={t('pagetitle.goal')} onBack={goBack} />
        <View style={[styles.center, styles.centerPadded]}>
          <Text style={[styles.question, { color: c.ink }]}>{t('goal.loadError')}</Text>
          <Button label={t('goal.retry')} onPress={load} />
        </View>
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
            options={eventOptions(sport)}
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
