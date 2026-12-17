import { useMemo, useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import type { ProfileInput } from '@/api/profile';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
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
import { Spacing, Type } from '@/constants/theme';
import { t, type Key } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { SportPicker } from './sport-picker';
import { useSports } from './use-sports';

// Draft state: strings while editing, converted to ProfileInput on submit.
// Diet and allergies are arrays of closed values (NUTRI-067).
type Draft = {
  age: string; sex: string | null; weight: string; height: string;
  goal: string | null; sport: string | null; level: string | null;
  days_per_week: string; session_minutes: string; equipment: string | null;
  body_fat_pct: string; diet_prefs: string[]; allergies: string[];
};

const EMPTY: Draft = {
  age: '', sex: null, weight: '', height: '', goal: null, sport: null, level: null,
  days_per_week: '', session_minutes: '', equipment: null, body_fat_pct: '', diet_prefs: [], allergies: [],
};

type Props = {
  initial?: Partial<Draft>;
  submitLabel: string;
  loading?: boolean;
  onSubmit: (data: ProfileInput) => void;
  /** The screen already draws a header above: drop the top breathing space. */
  compactTop?: boolean;
};

type MultiKey = 'diet_prefs' | 'allergies';
type SingleKey = Exclude<keyof Draft, MultiKey>;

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

function numeric(value: string): number {
  return Number(value.replace(',', '.'));
}

function inRange(value: string, min: number, max: number, integer = false): boolean {
  if (value === '') return false;
  const number = numeric(value);

  return Number.isFinite(number) && number >= min && number <= max && (!integer || Number.isInteger(number));
}

export function OnboardingWizard({ initial, submitLabel, loading, onSubmit, compactTop }: Props) {
  const c = useColors();
  const [step, setStep] = useState(0);
  const [d, setD] = useState<Draft>({ ...EMPTY, ...initial });

  const set = (k: SingleKey) => (v: string) => setD((prev) => ({ ...prev, [k]: v }));
  const setMany = (k: MultiKey) => (v: string[]) => setD((prev) => ({ ...prev, [k]: v }));

  const sports = useSports();

  const current = STEPS[step];
  const needsGeneralPlanHint =
    current.key === 'sport' && sports.sports.some((s) => s.key === d.sport && !s.engine_supported);
  const isLast = step === STEPS.length - 1;

  const stepValid = useMemo(() => {
    switch (current.key) {
      case 'age': return inRange(d.age, 14, 100, true);
      case 'weight': return inRange(d.weight, 30, 300);
      case 'height': return inRange(d.height, 120, 230);
      case 'days_per_week': return inRange(d.days_per_week, 1, 7, true);
      case 'session_minutes': return inRange(d.session_minutes, 10, 180, true);
      case 'body_fat_pct': return d.body_fat_pct === '' || inRange(d.body_fat_pct, 3, 60);
      default: return current.optional ? true : Boolean(d[current.key]);
    }
  }, [current, d]);

  const submit = () => {
    const data: ProfileInput = {
      age: numeric(d.age), sex: d.sex!, weight: numeric(d.weight), height: numeric(d.height),
      goal: d.goal!, sport: d.sport!, level: d.level!,
      days_per_week: numeric(d.days_per_week), session_minutes: numeric(d.session_minutes), equipment: d.equipment!,
    };
    if (d.body_fat_pct) data.body_fat_pct = numeric(d.body_fat_pct);
    // Always sent, empty included: editing the profile must be able to clear them.
    data.diet_prefs = d.diet_prefs;
    data.allergies = d.allergies;
    onSubmit(data);
  };

  return (
    <View style={{ flex: 1, backgroundColor: c.background }}>
      <View style={[styles.progressWrap, compactTop && { paddingTop: Spacing.two }]}>
        <StepBar steps={STEPS.length} current={step + 1} />
        <Text style={[styles.stepLabel, { color: c.inkMuted }]}>
          {t('onboarding.step', { current: step + 1, total: STEPS.length })}
        </Text>
      </View>

      <ScrollView contentContainerStyle={styles.body} keyboardShouldPersistTaps="handled">
        <Text style={[styles.question, { color: c.ink }]}>{t(current.title)}</Text>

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
          />
        )}

        {current.optional && (
          <Text style={[styles.help, { color: c.inkMuted }]}>
            {t(current.multi ? 'onboarding.multiHelp' : 'onboarding.optionalHelp')}
          </Text>
        )}
      </ScrollView>

      {/* Outside the scroll: visible wherever in the grid the sport was picked. */}
      {needsGeneralPlanHint && (
        <Reveal style={styles.hint}>
          <Text accessibilityLiveRegion="polite" style={[styles.help, { color: c.inkMuted }]}>
            {t('onboarding.sportGeneralPlanHint')}
          </Text>
        </Reveal>
      )}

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
  progressWrap: { paddingHorizontal: Spacing.three, paddingTop: Spacing.six, gap: Spacing.one },
  stepLabel: Type.secondary,
  body: { padding: Spacing.three, gap: Spacing.two },
  question: Type.subtitle,
  help: Type.secondary,
  hint: { paddingHorizontal: Spacing.three, paddingTop: Spacing.two },
  footer: { flexDirection: 'row', gap: Spacing.two, padding: Spacing.three, alignItems: 'center' },
});
