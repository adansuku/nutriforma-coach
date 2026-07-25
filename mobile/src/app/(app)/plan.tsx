import { useCallback, useEffect, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import * as plansApi from '@/api/plans';
import { Button } from '@/components/ui/button';
import { Brand } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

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
                <View key={e.session_exercise_id} style={styles.row}>
                  <Text style={[styles.rowLabel, { color: c.text }]}>{e.exercise.name}</Text>
                  <Text style={[styles.rowValue, { color: c.text }]}>{e.sets}×{e.reps}</Text>
                </View>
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
                <View key={m.id} style={styles.row}>
                  <Text style={[styles.rowLabel, { color: c.text }]}>{m.recipe.name}</Text>
                  <Text style={[styles.rowValue, { color: c.textSecondary }]}>{m.type}</Text>
                </View>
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
  rowLabel: { fontSize: 15, fontWeight: '500' },
  rowValue: { fontSize: 15, fontWeight: '700' },
  macros: { flexDirection: 'row', gap: 8 },
  macro: { flex: 1, borderRadius: 12, padding: 10, alignItems: 'center' },
  macroValue: { fontSize: 18, fontWeight: '800' },
  macroLabel: { fontSize: 11, textTransform: 'uppercase', letterSpacing: 0.5 },
});
