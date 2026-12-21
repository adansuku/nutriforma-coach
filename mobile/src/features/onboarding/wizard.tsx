import { useMemo, useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import Animated from 'react-native-reanimated';
import type { ProfileInput } from '@/api/profile';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { InlineNotice } from '@/components/ui/inline-notice';
import { MultiOptionGroup } from '@/components/ui/multi-option-group';
import { OptionGroup } from '@/components/ui/option-group';
import { Reveal } from '@/components/ui/reveal';
import { StepBar } from '@/components/ui/step-bar';
import {
  ALLERGIES,
  DIET_PREFS,
  EQUIPMENT,
  GOAL,
  LEVEL,
  SEX,
  translateOptions,
  type I18nOption,
  type Option,
} from '@/constants/profile-options';
import { Spacing, TouchTarget, Type } from '@/constants/theme';
import { t, type Key } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useMotion } from '@/hooks/use-motion';
import { useTopInset } from '@/hooks/use-top-inset';
import { useStepHeadingFocus } from '@/lib/focus-heading';
import {
  EMPTY_DRAFT,
  FOOD_AVERSIONS_MAX,
  SECONDARY_GOAL_MAX,
  isNumericKey,
  isValidNumber,
  parseNumber,
  rangeError,
  type Draft,
  type MultiKey,
  type SingleKey,
} from './fields';
import { SportPicker } from './sport-picker';
import { useSports } from './use-sports';

type Props = {
  initial?: Partial<Draft>;
  submitLabel: string;
  loading?: boolean;
  onSubmit: (data: ProfileInput) => void;
  /** Extra action on the progress row, visible on every step. */
  headerAction?: React.ReactNode;
  /** Why the last submit failed: shown and announced right above the button (A23). */
  error?: string | null;
};

type Step =
  | {
      key: SingleKey;
      title: Key;
      label?: Key;
      /** Example value (numbers only, not translated). */
      placeholder?: string;
      options?: Option[];
      optional?: boolean;
      numeric?: boolean;
      multi?: undefined;
    }
  | {
      key: MultiKey;
      title: Key;
      label: Key;
      /** Closed multi-choice chips; labels resolved through i18n at render. */
      multi: I18nOption[];
      optional: true;
    };

// One question per screen (canvas §2). Numeric answers stay keyboard-only;
// closed answers are chips, so the flow stays obvious for every age. Diet and
// allergies take several chips at once.
const STEPS: Step[] = [
  { key: 'sex', title: 'onboarding.sexTitle', options: SEX },
  { key: 'age', title: 'onboarding.ageTitle', label: 'onboarding.ageLabel', placeholder: '30', numeric: true },
  { key: 'weight', title: 'onboarding.weightTitle', label: 'onboarding.weightLabel', placeholder: '75', numeric: true },
  { key: 'height', title: 'onboarding.heightTitle', label: 'onboarding.heightLabel', placeholder: '175', numeric: true },
  { key: 'goal', title: 'onboarding.goalTitle', options: GOAL },
  { key: 'sport', title: 'onboarding.sportTitle' },
  { key: 'level', title: 'onboarding.levelTitle', options: LEVEL },
  { key: 'days_per_week', title: 'onboarding.daysTitle', label: 'onboarding.daysLabel', placeholder: '4', numeric: true },
  { key: 'session_minutes', title: 'onboarding.minutesTitle', label: 'onboarding.minutesLabel', placeholder: '45', numeric: true },
  { key: 'equipment', title: 'onboarding.equipmentTitle', options: EQUIPMENT },
  { key: 'body_fat_pct', title: 'onboarding.bodyFatTitle', label: 'onboarding.bodyFatLabel', placeholder: '—', optional: true, numeric: true },
  { key: 'diet_prefs', title: 'onboarding.dietTitle', label: 'onboarding.dietLabel', multi: DIET_PREFS, optional: true },
  { key: 'allergies', title: 'onboarding.allergiesTitle', label: 'onboarding.allergiesLabel', multi: ALLERGIES, optional: true },
];

export function OnboardingWizard({ initial, submitLabel, loading, onSubmit, headerAction, error }: Props) {
  const c = useColors();
  const topInset = useTopInset();
  const [step, setStep] = useState(0);
  const [d, setD] = useState<Draft>({ ...EMPTY_DRAFT, ...initial });

  const set = (k: SingleKey) => (v: string) => setD((prev) => ({ ...prev, [k]: v }));
  const setMany = (k: MultiKey) => (v: string[]) => setD((prev) => ({ ...prev, [k]: v }));

  const sports = useSports();
  const motion = useMotion();
  // A24: after «Siguiente»/«Atrás» the screen reader lands on the new question.
  const questionRef = useStepHeadingFocus(step);

  const current = STEPS[step];
  const needsGeneralPlanHint =
    current.key === 'sport' && sports.sports.some((s) => s.key === d.sport && !s.engine_supported);
  const isLast = step === STEPS.length - 1;

  const stepValid = useMemo(() => {
    if (isNumericKey(current.key)) return isValidNumber(current.key, d[current.key]);

    return current.optional ? true : Boolean(d[current.key]);
  }, [current, d]);

  const submit = () => {
    const data: ProfileInput = {
      age: parseNumber(d.age), sex: d.sex!, weight: parseNumber(d.weight), height: parseNumber(d.height),
      goal: d.goal!, sport: d.sport!, level: d.level!,
      days_per_week: parseNumber(d.days_per_week), session_minutes: parseNumber(d.session_minutes), equipment: d.equipment!,
    };
    if (d.body_fat_pct) data.body_fat_pct = parseNumber(d.body_fat_pct);
    // Always sent, empty included: editing the profile must be able to clear them.
    data.diet_prefs = d.diet_prefs;
    data.allergies = d.allergies;
    if (d.food_aversions.trim()) data.food_aversions = d.food_aversions.trim();
    if (d.secondary_goal.trim()) data.secondary_goal = d.secondary_goal.trim();
    onSubmit(data);
  };

  return (
    <View style={{ flex: 1, backgroundColor: c.background }}>
      <View style={[styles.progressWrap, { paddingTop: topInset + Spacing.two }]}>
        <StepBar steps={STEPS.length} current={step + 1} />
        <View style={styles.progressRow}>
          <Text style={[styles.stepLabel, { color: c.inkMuted }]}>
            {t('onboarding.step', { current: step + 1, total: STEPS.length })}
          </Text>
          {headerAction}
        </View>
      </View>

      <ScrollView contentContainerStyle={styles.scroll} keyboardShouldPersistTaps="handled">
        {/* Each step rises in (fade + 8 px), keyed by the step so it replays on
            «Siguiente» and «Atrás» (A24, T3); nothing moves under Reduce Motion. */}
        <Animated.View key={step} entering={motion.entering.slideUp} style={styles.body} testID="onboarding-step">
        {/* One decision per screen: the question is the big text (A26). */}
        <Text ref={questionRef} accessibilityRole="header" style={[styles.question, { color: c.ink }]}>
          {t(current.title)}
        </Text>

        {current.key === 'sex' && (
          <Text style={[styles.help, { color: c.inkMuted }]}>{t('onboarding.sexHelp')}</Text>
        )}

        {current.multi ? (
          <MultiOptionGroup
            label={t(current.label)}
            options={translateOptions(current.multi)}
            values={d[current.key]}
            onChange={setMany(current.key)}
            hideLabel
          />
        ) : current.key === 'sport' ? (
          <SportPicker
            sports={sports.sports}
            status={sports.status}
            onRetry={sports.retry}
            kind={sports.kind}
            value={d.sport}
            onChange={set('sport')}
            storedValue={initial?.sport}
          />
        ) : current.options ? (
          <OptionGroup
            label={t(current.title)}
            options={current.options}
            value={d[current.key] as string | null}
            onChange={set(current.key)}
            hideLabel
          />
        ) : (
          <Field
            label={current.label ? t(current.label) : ''}
            value={d[current.key] as string}
            onChangeText={set(current.key)}
            keyboardType={current.numeric ? 'numeric' : 'default'}
            placeholder={current.placeholder}
            autoCapitalize={current.numeric ? 'none' : 'sentences'}
            error={isNumericKey(current.key) ? rangeError(current.key, d[current.key]) : null}
          />
        )}

        {current.key === 'goal' && (
          <Field
            label={t('onboarding.secondaryGoalLabel')}
            value={d.secondary_goal}
            onChangeText={set('secondary_goal')}
            placeholder={t('onboarding.secondaryGoalPlaceholder')}
            multiline
            maxLength={SECONDARY_GOAL_MAX}
            autoCapitalize="sentences"
          />
        )}

        {current.optional && (
          <Text style={[styles.help, { color: c.inkMuted }]}>
            {t(current.multi ? 'onboarding.multiHelp' : 'onboarding.optionalHelp')}
          </Text>
        )}

        {current.key === 'allergies' && (
          <Field
            label={t('onboarding.aversionsLabel')}
            value={d.food_aversions}
            onChangeText={set('food_aversions')}
            placeholder={t('onboarding.aversionsPlaceholder')}
            multiline
            maxLength={FOOD_AVERSIONS_MAX}
            autoCapitalize="sentences"
          />
        )}
        </Animated.View>
      </ScrollView>

      {/* Outside the scroll: visible wherever in the grid the sport was picked. */}
      {needsGeneralPlanHint && (
        <Reveal style={styles.hint}>
          <Text accessibilityLiveRegion="polite" style={[styles.help, { color: c.inkMuted }]}>
            {t('onboarding.sportGeneralPlanHint')}
          </Text>
        </Reveal>
      )}

      {error ? (
        <View style={styles.error}>
          <InlineNotice tone="danger" message={error} />
        </View>
      ) : null}

      <View style={styles.footer}>
        {step > 0 && (
          <Button label={t('onboarding.back')} variant="tertiary" onPress={() => setStep(step - 1)} />
        )}
        <View style={{ flex: 1 }}>
          <Button
            label={isLast ? submitLabel : t('onboarding.next')}
            onPress={() => (isLast ? submit() : setStep(step + 1))}
            disabled={!stepValid}
            loading={isLast && loading}
          />
        </View>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  progressWrap: { paddingHorizontal: Spacing.screen, gap: Spacing.one },
  progressRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', minHeight: TouchTarget },
  stepLabel: Type.secondary,
  scroll: { flexGrow: 1 },
  body: { paddingHorizontal: Spacing.screen, paddingVertical: Spacing.three, gap: Spacing.two },
  question: Type.title,
  help: Type.secondary,
  hint: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.two },
  error: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.two },
  footer: {
    flexDirection: 'row',
    gap: Spacing.two,
    paddingHorizontal: Spacing.screen,
    paddingVertical: Spacing.three,
    alignItems: 'center',
  },
});
