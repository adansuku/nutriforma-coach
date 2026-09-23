import { useCallback, useEffect, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import * as exercisesApi from '@/api/exercises';
import * as plansApi from '@/api/plans';
import * as recipesApi from '@/api/recipes';
import * as substitutionsApi from '@/api/substitutions';
import { Button } from '@/components/ui/button';
import { OptionGroup } from '@/components/ui/option-group';
import { Brand } from '@/constants/theme';
import { EXERCISE_REASONS, MEAL_REASONS } from '@/features/plan/substitution-reasons';
import { useColors } from '@/hooks/use-colors';

type ExerciseRowProps = {
  exercise: plansApi.PlannedExercise;
  onSubstituted: () => Promise<void>;
};

function ExerciseRow({ exercise, onSubstituted }: ExerciseRowProps) {
  const c = useColors();
  const [expanded, setExpanded] = useState(false);
  const [alternatives, setAlternatives] = useState<exercisesApi.Exercise[] | null>(null);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [reason, setReason] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const toggle = async () => {
    if (expanded) {
      setExpanded(false);
      return;
    }
    setExpanded(true);
    setError(null);
    if (alternatives === null) {
      const list = await exercisesApi
        .listExercises({ muscle_group: exercise.exercise.muscle_group ?? undefined })
        .catch(() => []);
      setAlternatives(list.filter((e) => e.id !== exercise.exercise.id));
    }
  };

  const confirm = async () => {
    if (!selectedId || busy) return;
    setBusy(true);
    setError(null);
    try {
      await substitutionsApi.substituteExercise(exercise.session_exercise_id, {
        exercise_id: selectedId,
        reason: (reason as substitutionsApi.SubstitutionReason) || undefined,
      });
      await onSubstituted();
      setExpanded(false);
      setSelectedId(null);
      setReason(null);
      setAlternatives(null);
    } catch {
      setError('No pudimos sustituir el ejercicio. Inténtalo de nuevo.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <View>
      <View style={styles.row}>
        <Text style={[styles.rowLabel, { color: c.text }]}>{exercise.exercise.name}</Text>
        <View style={styles.rowRight}>
          <Text style={[styles.rowValue, { color: c.text }]}>{exercise.sets}×{exercise.reps}</Text>
          <Pressable onPress={toggle} disabled={busy}>
            <Text style={[styles.linkText, busy && styles.linkTextDisabled]}>Sustituir</Text>
          </Pressable>
        </View>
      </View>

      {expanded && (
        <View style={[styles.substitutionBox, { backgroundColor: c.background }]}>
          {alternatives === null ? (
            <ActivityIndicator color={Brand.green} />
          ) : alternatives.length === 0 ? (
            <Text style={[styles.muted, { color: c.textSecondary }]}>No hay alternativas disponibles.</Text>
          ) : (
            <>
              <OptionGroup
                label="Alternativa"
                options={alternatives.map((a) => ({ value: a.id, label: a.name }))}
                value={selectedId}
                onChange={setSelectedId}
              />
              <OptionGroup label="Motivo (opcional)" options={EXERCISE_REASONS} value={reason} onChange={setReason} />
              {error && <Text style={styles.error}>{error}</Text>}
              <Button label="Confirmar" onPress={confirm} loading={busy} disabled={!selectedId || busy} />
            </>
          )}
        </View>
      )}
    </View>
  );
}

type MealRowProps = {
  meal: plansApi.NutritionPlan['meals'][number];
  onSubstituted: () => Promise<void>;
};

function MealRow({ meal, onSubstituted }: MealRowProps) {
  const c = useColors();
  const [expanded, setExpanded] = useState(false);
  const [alternatives, setAlternatives] = useState<recipesApi.Recipe[] | null>(null);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [reason, setReason] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const toggle = async () => {
    if (expanded) {
      setExpanded(false);
      return;
    }
    setExpanded(true);
    setError(null);
    if (alternatives === null) {
      const list = await recipesApi.listRecipes().catch(() => []);
      setAlternatives(list.filter((r) => r.id !== meal.recipe.id));
    }
  };

  const confirm = async () => {
    if (!selectedId || busy) return;
    setBusy(true);
    setError(null);
    try {
      await substitutionsApi.substituteMeal(meal.id, {
        recipe_id: selectedId,
        reason: (reason as substitutionsApi.SubstitutionReason) || undefined,
      });
      await onSubstituted();
      setExpanded(false);
      setSelectedId(null);
      setReason(null);
      setAlternatives(null);
    } catch {
      setError('No pudimos sustituir la comida. Inténtalo de nuevo.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <View>
      <View style={styles.row}>
        <Text style={[styles.rowLabel, { color: c.text }]}>{meal.recipe.name}</Text>
        <View style={styles.rowRight}>
          <Text style={[styles.rowValue, { color: c.textSecondary }]}>{meal.type}</Text>
          <Pressable onPress={toggle} disabled={busy}>
            <Text style={[styles.linkText, busy && styles.linkTextDisabled]}>Sustituir</Text>
          </Pressable>
        </View>
      </View>

      {expanded && (
        <View style={[styles.substitutionBox, { backgroundColor: c.background }]}>
          {alternatives === null ? (
            <ActivityIndicator color={Brand.green} />
          ) : alternatives.length === 0 ? (
            <Text style={[styles.muted, { color: c.textSecondary }]}>No hay alternativas disponibles.</Text>
          ) : (
            <>
              <OptionGroup
                label="Alternativa"
                options={alternatives.map((a) => ({ value: a.id, label: a.name }))}
                value={selectedId}
                onChange={setSelectedId}
              />
              <OptionGroup label="Motivo (opcional)" options={MEAL_REASONS} value={reason} onChange={setReason} />
              {error && <Text style={styles.error}>{error}</Text>}
              <Button label="Confirmar" onPress={confirm} loading={busy} disabled={!selectedId || busy} />
            </>
          )}
        </View>
      )}
    </View>
  );
}

export default function Plan() {
  const c = useColors();

  const [training, setTraining] = useState<plansApi.TrainingPlan | null>(null);
  const [nutrition, setNutrition] = useState<plansApi.NutritionPlan | null>(null);
  const [loading, setLoading] = useState(true);
  const [generating, setGenerating] = useState(false);

  const load = useCallback(async () => {
    const [t, n] = await Promise.all([
      plansApi.latestTrainingPlan().catch(() => null),
      plansApi.latestNutritionPlan().catch(() => null),
    ]);
    setTraining(t);
    setNutrition(n);
    setLoading(false);
  }, []);

  // Fetch on mount. All setState calls in `load` run after an await (never
  // synchronously in the effect body), so this is a safe data-fetch effect;
  // the rule can't see past the async boundary.
  // eslint-disable-next-line react-hooks/set-state-in-effect
  useEffect(() => { load(); }, [load]);

  const generate = async () => {
    setGenerating(true);
    try {
      const [t, n] = await Promise.all([plansApi.generateTrainingPlan(), plansApi.generateNutritionPlan()]);
      setTraining(t);
      setNutrition(n);
    } catch {
      // Most likely: profile not completed yet. Shown by the empty state.
    } finally {
      setGenerating(false);
    }
  };

  if (loading) {
    return <View style={[styles.center, { backgroundColor: c.background }]}><ActivityIndicator color={Brand.green} /></View>;
  }

  const today = training?.sessions?.[0];
  const todayMeals = nutrition?.meals?.filter((m) => m.day === 1) ?? [];

  return (
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={styles.container}>
      <Text style={[styles.h1, { color: c.text }]}>Tu plan</Text>

      {!training && !nutrition ? (
        <View style={[styles.card, { backgroundColor: c.backgroundElement }]}>
          <Text style={[styles.cardTitle, { color: c.text }]}>Aún no tienes plan</Text>
          <Text style={[styles.muted, { color: c.textSecondary }]}>
            Genera tu primer plan de entrenamiento y nutrición a partir de tu perfil.
          </Text>
          <Button label="Generar mi plan" onPress={generate} loading={generating} />
        </View>
      ) : (
        <>
          {today && (
            <View style={[styles.card, { backgroundColor: c.backgroundElement }]}>
              <Text style={styles.eyebrow}>Entreno de hoy · {today.type}</Text>
              {today.exercises.map((e) => (
                <ExerciseRow key={e.session_exercise_id} exercise={e} onSubstituted={load} />
              ))}
            </View>
          )}

          {nutrition && (
            <View style={[styles.card, { backgroundColor: c.backgroundElement }]}>
              <Text style={styles.eyebrow}>Nutrición · {nutrition.target_kcal} kcal</Text>
              <View style={styles.macros}>
                {[['Prot', nutrition.protein], ['Hidr', nutrition.carbs], ['Grasa', nutrition.fat]].map(([l, v]) => (
                  <View key={l as string} style={[styles.macro, { backgroundColor: c.background }]}>
                    <Text style={[styles.macroValue, { color: c.text }]}>{Math.round(v as number)}</Text>
                    <Text style={[styles.macroLabel, { color: c.textSecondary }]}>{l}</Text>
                  </View>
                ))}
              </View>
              {todayMeals.map((m) => (
                <MealRow key={m.id} meal={m} onSubstituted={load} />
              ))}
            </View>
          )}
        </>
      )}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  container: { padding: 20, gap: 16, paddingTop: 60 },
  h1: { fontSize: 32, fontWeight: '800', letterSpacing: -0.5 },
  card: { borderRadius: 20, padding: 18, gap: 12 },
  cardTitle: { fontSize: 18, fontWeight: '700' },
  eyebrow: { fontSize: 12, fontWeight: '700', textTransform: 'uppercase', letterSpacing: 1, color: Brand.greenDeep },
  muted: { fontSize: 14 },
  row: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' },
  rowRight: { flexDirection: 'row', alignItems: 'center', gap: 12 },
  rowLabel: { fontSize: 15, fontWeight: '500' },
  rowValue: { fontSize: 15, fontWeight: '700' },
  linkText: { fontSize: 13, fontWeight: '700', color: Brand.greenDeep },
  linkTextDisabled: { opacity: 0.4 },
  substitutionBox: { borderRadius: 14, padding: 14, gap: 12, marginTop: 8, marginBottom: 4 },
  error: { fontSize: 13, color: '#d14343' },
  macros: { flexDirection: 'row', gap: 8 },
  macro: { flex: 1, borderRadius: 12, padding: 10, alignItems: 'center' },
  macroValue: { fontSize: 18, fontWeight: '800' },
  macroLabel: { fontSize: 11, textTransform: 'uppercase', letterSpacing: 0.5 },
});
