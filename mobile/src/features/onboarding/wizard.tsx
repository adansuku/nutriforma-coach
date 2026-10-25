import { useMemo, useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import type { ProfileInput } from '@/api/profile';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { OptionGroup } from '@/components/ui/option-group';
import { EQUIPMENT, GOAL, LEVEL, SEX, SPORT } from '@/constants/profile-options';
import { Brand, Radius, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

// Draft state: strings while editing, converted to ProfileInput on submit.
type Draft = {
  age: string; sex: string | null; weight: string; height: string;
  goal: string | null; sport: string | null; level: string | null;
  days_per_week: string; session_minutes: string; equipment: string | null;
  body_fat_pct: string; diet_prefs: string; allergies: string;
};

const EMPTY: Draft = {
  age: '', sex: null, weight: '', height: '', goal: null, sport: null, level: null,
  days_per_week: '', session_minutes: '', equipment: null, body_fat_pct: '', diet_prefs: '', allergies: '',
};

type Props = {
  initial?: Partial<Draft>;
  submitLabel: string;
  loading?: boolean;
  onSubmit: (data: ProfileInput) => void;
};

const STEPS = ['Tus datos', 'Objetivo', 'Disponibilidad', 'Nutrición'] as const;

export function OnboardingWizard({ initial, submitLabel, loading, onSubmit }: Props) {
  const c = useColors();
  const [step, setStep] = useState(0);
  const [d, setD] = useState<Draft>({ ...EMPTY, ...initial });

  const set = (k: keyof Draft) => (v: string) => setD((prev) => ({ ...prev, [k]: v }));

  // Required fields per step (nutrition step is all-optional).
  const stepValid = useMemo(() => {
    switch (step) {
      case 0: return !!(d.age && d.sex && d.weight && d.height);
      case 1: return !!(d.goal && d.sport && d.level);
      case 2: return !!(d.days_per_week && d.session_minutes && d.equipment);
      default: return true;
    }
  }, [step, d]);

  const isLast = step === STEPS.length - 1;

  const submit = () => {
    const data: ProfileInput = {
      age: Number(d.age), sex: d.sex!, weight: Number(d.weight), height: Number(d.height),
      goal: d.goal!, sport: d.sport!, level: d.level!,
      days_per_week: Number(d.days_per_week), session_minutes: Number(d.session_minutes), equipment: d.equipment!,
    };
    if (d.body_fat_pct) data.body_fat_pct = Number(d.body_fat_pct);
    if (d.diet_prefs) data.diet_prefs = d.diet_prefs;
    if (d.allergies) data.allergies = d.allergies;
    onSubmit(data);
  };

  return (
    <View style={{ flex: 1, backgroundColor: c.background }}>
      {/* progress bar */}
      <View style={styles.progressWrap}>
        <View style={[styles.progressTrack, { backgroundColor: c.surface }]}>
          <View style={[styles.progressFill, { width: `${((step + 1) / STEPS.length) * 100}%` }]} />
        </View>
        <Text style={[styles.stepLabel, { color: c.inkMuted }]}>Paso {step + 1} de {STEPS.length} · {STEPS[step]}</Text>
      </View>

      <ScrollView contentContainerStyle={styles.body} keyboardShouldPersistTaps="handled">
        {step === 0 && (
          <>
            <Field label="Edad" value={d.age} onChangeText={set('age')} keyboardType="numeric" placeholder="30" />
            <OptionGroup label="Sexo" options={SEX} value={d.sex} onChange={set('sex')} />
            <Field label="Peso (kg)" value={d.weight} onChangeText={set('weight')} keyboardType="numeric" placeholder="75" />
            <Field label="Altura (cm)" value={d.height} onChangeText={set('height')} keyboardType="numeric" placeholder="175" />
          </>
        )}
        {step === 1 && (
          <>
            <OptionGroup label="Objetivo" options={GOAL} value={d.goal} onChange={set('goal')} />
            <OptionGroup label="Deporte" options={SPORT} value={d.sport} onChange={set('sport')} />
            <OptionGroup label="Nivel" options={LEVEL} value={d.level} onChange={set('level')} />
          </>
        )}
        {step === 2 && (
          <>
            <Field label="Días por semana" value={d.days_per_week} onChangeText={set('days_per_week')} keyboardType="numeric" placeholder="4" />
            <Field label="Minutos por sesión" value={d.session_minutes} onChangeText={set('session_minutes')} keyboardType="numeric" placeholder="45" />
            <OptionGroup label="Material" options={EQUIPMENT} value={d.equipment} onChange={set('equipment')} />
          </>
        )}
        {step === 3 && (
          <>
            <Field label="% de grasa (opcional)" value={d.body_fat_pct} onChangeText={set('body_fat_pct')} keyboardType="numeric" placeholder="—" />
            <Field label="Preferencias de dieta (opcional)" value={d.diet_prefs} onChangeText={set('diet_prefs')} placeholder="vegetariano, sin gluten…" />
            <Field label="Alergias (opcional)" value={d.allergies} onChangeText={set('allergies')} placeholder="frutos secos…" />
          </>
        )}
      </ScrollView>

      <View style={styles.footer}>
        {step > 0 && (
          <Button label="Atrás" variant="tertiary" onPress={() => setStep(step - 1)} />
        )}
        <View style={{ flex: 1 }}>
          <Button
            label={isLast ? submitLabel : 'Siguiente'}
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
  progressWrap: { paddingHorizontal: 24, paddingTop: 56, gap: 8 },
  progressTrack: { height: 8, borderRadius: Radius.pill, overflow: 'hidden' },
  progressFill: { height: 8, borderRadius: Radius.pill, backgroundColor: Brand.green },
  stepLabel: Type.secondaryStrong,
  body: { padding: 24, gap: 20 },
  footer: { flexDirection: 'row', gap: 12, padding: 20, alignItems: 'center' },
});
