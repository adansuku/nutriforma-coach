import { useCallback, useEffect, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import * as checkinsApi from '@/api/checkins';
import { createInjury } from '@/api/injuries';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { OptionGroup } from '@/components/ui/option-group';
import { Brand } from '@/constants/theme';
import { needsClinicalDisclaimer } from '@/features/checkin/clinical';
import { formatKcalPercent, formatVolumePercent } from '@/features/checkin/format';
import {
  ADHERENCE_OPTIONS,
  DIGEST_BLOATING_OPTIONS,
  DIGEST_TRANSIT_OPTIONS,
  ENERGY_OPTIONS,
  HUNGER_OPTIONS,
  SLEEP_OPTIONS,
} from '@/features/checkin/scale-labels';
import { useColors } from '@/hooks/use-colors';

const CLINICAL_DISCLAIMER =
  'Nutriforma es una herramienta de bienestar y educación nutricional. No diagnostica, ' +
  'previene ni trata enfermedades, no es un dispositivo médico y no sustituye la consulta ' +
  'con tu médico o dietista-nutricionista. No apta para personas con trastornos de la ' +
  'conducta alimentaria. Si tienes síntomas digestivos persistentes o una condición de ' +
  'salud, consulta a un profesional.';

type Scale = 'energy' | 'hunger' | 'sleep' | 'adherence' | 'digest_bloating' | 'digest_transit';

type FormState = Partial<Record<Scale, string>> & {
  weight: string;
  workouts_done: string;
  rpe: string;
  performance: string;
  hasNewInjury: boolean;
  injuryArea: string;
  injuryNote: string;
};

const EMPTY_FORM: FormState = {
  weight: '',
  workouts_done: '',
  rpe: '',
  performance: '',
  hasNewInjury: false,
  injuryArea: '',
  injuryNote: '',
};

export default function Checkin() {
  const c = useColors();

  const [loading, setLoading] = useState(true);
  const [prepare, setPrepare] = useState<checkinsApi.CheckinPrepare | null>(null);
  const [existingCheckin, setExistingCheckin] = useState<checkinsApi.Checkin | null>(null);
  const [existingAdjustment, setExistingAdjustment] = useState<checkinsApi.Adjustment | null>(null);

  const [form, setForm] = useState<FormState>(EMPTY_FORM);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [result, setResult] = useState<{ checkin: checkinsApi.Checkin; adjustment: checkinsApi.Adjustment | null } | null>(
    null,
  );

  const load = useCallback(async () => {
    const [prep, checkins, adjustments] = await Promise.all([
      checkinsApi.prepareCheckin(),
      checkinsApi.listCheckins(),
      checkinsApi.listAdjustments(),
    ]);
    setPrepare(prep);

    const already = checkins.find((ck) => ck.week === prep.week) ?? null;
    setExistingCheckin(already);
    if (already) {
      setExistingAdjustment(adjustments.find((a) => a.checkin_id === already.id) ?? null);
    }
    if (prep.weight != null) {
      setForm((f) => ({ ...f, weight: String(prep.weight) }));
    }
    setLoading(false);
  }, []);

  // Fetch on mount. All setState calls in `load` run after an await (never
  // synchronously in the effect body), so this is a safe data-fetch effect.
  // eslint-disable-next-line react-hooks/set-state-in-effect
  useEffect(() => { load(); }, [load]);

  const setScale = (scale: Scale) => (value: string) => setForm((f) => ({ ...f, [scale]: value }));
  const setField = (key: keyof FormState) => (value: string) => setForm((f) => ({ ...f, [key]: value }));

  const submit = async () => {
    if (!prepare) return;
    setSubmitting(true);
    setError(null);
    try {
      const input: checkinsApi.CheckinInput = { week: prepare.week };
      if (form.weight) input.weight = Number(form.weight);
      if (form.energy) input.energy = Number(form.energy);
      if (form.hunger) input.hunger = Number(form.hunger);
      if (form.sleep) input.sleep = Number(form.sleep);
      if (form.adherence) input.adherence = Number(form.adherence);
      if (form.workouts_done) input.workouts_done = Number(form.workouts_done);
      if (form.digest_bloating) input.digest_bloating = Number(form.digest_bloating);
      if (form.digest_transit) input.digest_transit = Number(form.digest_transit);
      if (form.rpe) input.rpe = Number(form.rpe);
      if (form.performance) input.performance = Number(form.performance);

      const created = await checkinsApi.createCheckin(input);
      setResult(created);

      if (form.hasNewInjury && form.injuryArea) {
        createInjury({ area: form.injuryArea, note: form.injuryNote || undefined }).catch(() => {
          // The check-in itself already succeeded; the injury report is best-effort.
        });
      }
    } catch {
      setError('No pudimos guardar tu check-in. Revisa los datos e inténtalo de nuevo.');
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

  const outcome = result ?? (existingCheckin ? { checkin: existingCheckin, adjustment: existingAdjustment } : null);

  // The outcome disclaimer uses the actual (persisted) checkin's digestive
  // signals, not the live form — a returning user viewing their summary must
  // see it whenever THEIR week's data warranted it, not the (empty) form state.
  const showOutcomeDisclaimer = outcome
    ? needsClinicalDisclaimer({
        digestBloating: outcome.checkin.digest_bloating,
        digestTransit: outcome.checkin.digest_transit,
        rule: outcome.adjustment?.rule,
      })
    : false;

  const showFormDisclaimer = needsClinicalDisclaimer({
    digestBloating: form.digest_bloating ? Number(form.digest_bloating) : null,
    digestTransit: form.digest_transit ? Number(form.digest_transit) : null,
  });

  return (
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={styles.container}>
      <Text style={[styles.h1, { color: c.text }]}>Check-in</Text>

      {outcome ? (
        <View style={[styles.card, { backgroundColor: c.backgroundElement }]}>
          <Text style={styles.eyebrow}>Semana {outcome.checkin.week} · completado</Text>
          {outcome.adjustment ? (
            <>
              <Text style={[styles.cardTitle, { color: c.text }]}>Ajustamos tu plan</Text>
              <Text style={[styles.muted, { color: c.textSecondary }]}>{outcome.adjustment.notes}</Text>
              <View style={styles.macros}>
                {outcome.adjustment.delta_kcal != null && outcome.adjustment.delta_kcal !== 0 && (
                  <View style={[styles.macro, { backgroundColor: c.background }]}>
                    <Text style={[styles.macroValue, { color: c.text }]}>
                      {formatKcalPercent(outcome.adjustment.delta_kcal)}
                    </Text>
                    <Text style={[styles.macroLabel, { color: c.textSecondary }]}>Calorías</Text>
                  </View>
                )}
                {outcome.adjustment.delta_volume != null && outcome.adjustment.delta_volume !== 0 && (
                  <View style={[styles.macro, { backgroundColor: c.background }]}>
                    <Text style={[styles.macroValue, { color: c.text }]}>
                      {formatVolumePercent(outcome.adjustment.delta_volume)}
                    </Text>
                    <Text style={[styles.macroLabel, { color: c.textSecondary }]}>Volumen</Text>
                  </View>
                )}
              </View>
            </>
          ) : (
            <>
              <Text style={[styles.cardTitle, { color: c.text }]}>Sin ajustes esta semana</Text>
              <Text style={[styles.muted, { color: c.textSecondary }]}>Todo va según lo previsto — sigue así.</Text>
            </>
          )}
          {showOutcomeDisclaimer && (
            <Text style={[styles.disclaimer, { color: c.textSecondary }]}>{CLINICAL_DISCLAIMER}</Text>
          )}
        </View>
      ) : (
        <View style={[styles.card, { backgroundColor: c.backgroundElement }]}>
          <Text style={styles.eyebrow}>
            Semana {prepare?.week} · {prepare?.workouts_planned ?? 0} entrenos planificados
          </Text>

          <Field
            label="Peso (kg)"
            keyboardType="numeric"
            value={form.weight}
            onChangeText={setField('weight')}
          />
          <Field
            label="Entrenos completados"
            keyboardType="numeric"
            value={form.workouts_done}
            onChangeText={setField('workouts_done')}
          />

          <OptionGroup label="Energía" options={ENERGY_OPTIONS} value={form.energy ?? null} onChange={setScale('energy')} />
          <OptionGroup label="Hambre" options={HUNGER_OPTIONS} value={form.hunger ?? null} onChange={setScale('hunger')} />
          <OptionGroup label="Sueño" options={SLEEP_OPTIONS} value={form.sleep ?? null} onChange={setScale('sleep')} />
          <OptionGroup
            label="Adherencia al plan"
            options={ADHERENCE_OPTIONS}
            value={form.adherence ?? null}
            onChange={setScale('adherence')}
          />
          <OptionGroup
            label="Hinchazón digestiva"
            options={DIGEST_BLOATING_OPTIONS}
            value={form.digest_bloating ?? null}
            onChange={setScale('digest_bloating')}
          />
          <OptionGroup
            label="Tránsito intestinal"
            options={DIGEST_TRANSIT_OPTIONS}
            value={form.digest_transit ?? null}
            onChange={setScale('digest_transit')}
          />

          <Field label="RPE (esfuerzo, 1-10)" keyboardType="numeric" value={form.rpe} onChangeText={setField('rpe')} />
          <Field
            label="Rendimiento (1-5)"
            keyboardType="numeric"
            value={form.performance}
            onChangeText={setField('performance')}
          />

          <OptionGroup
            label="¿Molestia o lesión nueva esta semana?"
            options={[{ value: 'yes', label: 'Sí' }, { value: 'no', label: 'No' }]}
            value={form.hasNewInjury ? 'yes' : 'no'}
            onChange={(v) => setForm((f) => ({ ...f, hasNewInjury: v === 'yes' }))}
          />
          {form.hasNewInjury && (
            <>
              <Field label="Zona" value={form.injuryArea} onChangeText={setField('injuryArea')} />
              <Field label="Nota (opcional)" value={form.injuryNote} onChangeText={setField('injuryNote')} />
            </>
          )}

          {showFormDisclaimer && (
            <Text style={[styles.disclaimer, { color: c.textSecondary }]}>{CLINICAL_DISCLAIMER}</Text>
          )}

          {error && <Text style={styles.error}>{error}</Text>}

          <Button label="Enviar check-in" onPress={submit} loading={submitting} />
        </View>
      )}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  container: { padding: 20, gap: 16, paddingTop: 60 },
  h1: { fontSize: 32, fontWeight: '800', letterSpacing: -0.5 },
  card: { borderRadius: 20, padding: 18, gap: 14 },
  cardTitle: { fontSize: 18, fontWeight: '700' },
  eyebrow: { fontSize: 12, fontWeight: '700', textTransform: 'uppercase', letterSpacing: 1, color: Brand.greenDeep },
  muted: { fontSize: 14, lineHeight: 20 },
  macros: { flexDirection: 'row', gap: 8 },
  macro: { flex: 1, borderRadius: 12, padding: 10, alignItems: 'center' },
  macroValue: { fontSize: 18, fontWeight: '800' },
  macroLabel: { fontSize: 11, textTransform: 'uppercase', letterSpacing: 0.5 },
  disclaimer: { fontSize: 12, lineHeight: 17, fontStyle: 'italic' },
  error: { fontSize: 13, color: '#d14343' },
});
