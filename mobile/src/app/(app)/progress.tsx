import { useCallback, useEffect, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import Animated, { FadeIn, useReducedMotion } from 'react-native-reanimated';
import * as measurementsApi from '@/api/measurements';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { Brand } from '@/constants/theme';
import { LineChart } from '@/features/progress/line-chart';
import { useColors } from '@/hooks/use-colors';

const SERIES: { key: keyof measurementsApi.ProgressSeries; label: string; color: string }[] = [
  { key: 'weight', label: 'Peso', color: Brand.green },
  { key: 'adherence', label: 'Adherencia', color: Brand.greenDeep },
  { key: 'performance', label: 'Rendimiento', color: Brand.green },
  { key: 'energy', label: 'Energía', color: Brand.greenDeep },
];

function todayIso() {
  return new Date().toISOString().slice(0, 10);
}

export default function Progress() {
  const c = useColors();
  const reducedMotion = useReducedMotion();

  const [measurements, setMeasurements] = useState<measurementsApi.Measurement[]>([]);
  const [series, setSeries] = useState<measurementsApi.ProgressSeries | null>(null);
  const [loading, setLoading] = useState(true);

  const [weight, setWeight] = useState('');
  const [bodyFatPct, setBodyFatPct] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    const [ms, s] = await Promise.all([measurementsApi.listMeasurements(), measurementsApi.getProgress()]);
    setMeasurements(ms);
    setSeries(s);
    setLoading(false);
  }, []);

  // Fetch on mount. All setState calls in `load` run after an await (never
  // synchronously in the effect body), so this is a safe data-fetch effect.
  // eslint-disable-next-line react-hooks/set-state-in-effect
  useEffect(() => { load(); }, [load]);

  const submit = async () => {
    if (!weight) return;
    setSubmitting(true);
    setError(null);
    try {
      const input: measurementsApi.MeasurementInput = { date: todayIso(), weight: Number(weight) };
      if (bodyFatPct) input.body_fat_pct = Number(bodyFatPct);

      await measurementsApi.createMeasurement(input);
      // Re-fetch so the chart reflects the new data point immediately,
      // instead of hand-appending a point we'd have to guess the exact
      // server-computed shape of.
      const [ms, s] = await Promise.all([measurementsApi.listMeasurements(), measurementsApi.getProgress()]);
      setMeasurements(ms);
      setSeries(s);
      setWeight('');
      setBodyFatPct('');
    } catch {
      setError('No pudimos guardar tu medida. Revisa los datos e inténtalo de nuevo.');
    } finally {
      setSubmitting(false);
    }
  };

  if (loading) {
    return (
      <View style={[styles.center, { backgroundColor: c.background }]}>
        <ActivityIndicator color={Brand.green} />
      </View>
    );
  }

  const hasMeasurements = measurements.length > 0;
  const CardWrapper = reducedMotion ? View : Animated.View;
  const cardAnimProps = reducedMotion ? {} : { entering: FadeIn.duration(300) };

  return (
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={styles.container}>
      <Text style={[styles.h1, { color: c.text }]}>Progreso</Text>

      {!hasMeasurements && (
        <View style={[styles.card, { backgroundColor: c.backgroundElement }]}>
          <Text style={[styles.cardTitle, { color: c.text }]}>Aún no tienes medidas</Text>
          <Text style={[styles.muted, { color: c.textSecondary }]}>
            Registra tu primera medida para empezar a ver tu evolución.
          </Text>
        </View>
      )}

      {hasMeasurements &&
        series &&
        SERIES.filter((s) => series[s.key].length > 0).map((s) => (
          <CardWrapper key={s.key} style={[styles.card, { backgroundColor: c.backgroundElement }]} {...cardAnimProps}>
            <Text style={styles.eyebrow}>{s.label}</Text>
            <LineChart data={series[s.key]} color={s.color} />
          </CardWrapper>
        ))}

      <View style={[styles.card, { backgroundColor: c.backgroundElement }]}>
        <Text style={[styles.cardTitle, { color: c.text }]}>Registra tu primera medida</Text>
        <Field label="Peso (kg)" keyboardType="numeric" value={weight} onChangeText={setWeight} />
        <Field
          label="% Grasa corporal (opcional)"
          keyboardType="numeric"
          value={bodyFatPct}
          onChangeText={setBodyFatPct}
        />
        {error && <Text style={styles.error}>{error}</Text>}
        <Button label="Guardar medida" onPress={submit} loading={submitting} disabled={!weight} />
      </View>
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
  muted: { fontSize: 14, lineHeight: 20 },
  error: { fontSize: 13, color: '#d14343' },
});
