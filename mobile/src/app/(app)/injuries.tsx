import { useCallback, useEffect, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import * as injuriesApi from '@/api/injuries';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { OptionGroup } from '@/components/ui/option-group';
import { Brand } from '@/constants/theme';
import { INJURY_AREAS } from '@/constants/profile-options';
import { useColors } from '@/hooks/use-colors';

function areaLabel(area: string) {
  return INJURY_AREAS.find((o) => o.value === area)?.label ?? area;
}

export default function Injuries() {
  const c = useColors();

  const [injuries, setInjuries] = useState<injuriesApi.Injury[]>([]);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState(false);

  const [area, setArea] = useState<string | null>(null);
  const [note, setNote] = useState('');
  const [saving, setSaving] = useState(false);
  const [deletingId, setDeletingId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState(false);

  const load = useCallback(async () => {
    setLoadError(false);
    try {
      const list = await injuriesApi.listInjuries();
      setInjuries(list);
    } catch {
      setLoadError(true);
    } finally {
      setLoading(false);
    }
  }, []);

  // eslint-disable-next-line react-hooks/set-state-in-effect
  useEffect(() => { load(); }, [load]);

  const busy = saving || deletingId !== null;

  const submit = async () => {
    if (!area || busy) return;
    setSaving(true);
    setError(null);
    try {
      await injuriesApi.createInjury({ area, note: note || undefined });
      const list = await injuriesApi.listInjuries();
      setInjuries(list);
      setArea(null);
      setNote('');
      setNotice(true);
    } catch {
      setError('No pudimos guardar la lesión. Revisa los datos e inténtalo de nuevo.');
    } finally {
      setSaving(false);
    }
  };

  const remove = async (id: string) => {
    if (busy) return;
    setDeletingId(id);
    setError(null);
    try {
      await injuriesApi.deleteInjury(id);
      const list = await injuriesApi.listInjuries();
      setInjuries(list);
      setNotice(true);
    } catch {
      setError('No pudimos eliminar la lesión. Inténtalo de nuevo.');
    } finally {
      setDeletingId(null);
    }
  };

  if (loading) {
    return (
      <View style={[styles.center, { backgroundColor: c.background }]}>
        <ActivityIndicator color={Brand.green} />
      </View>
    );
  }

  if (loadError) {
    return (
      <View style={[styles.center, styles.centerPadded, { backgroundColor: c.background }]}>
        <Text style={[styles.cardTitle, { color: c.text }]}>No pudimos cargar tus lesiones</Text>
        <Text style={[styles.muted, { color: c.textSecondary }]}>Comprueba tu conexión e inténtalo de nuevo.</Text>
        <Button label="Reintentar" onPress={() => { setLoading(true); load(); }} />
      </View>
    );
  }

  const hasInjuries = injuries.length > 0;

  return (
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={styles.container}>
      <Text style={[styles.h1, { color: c.text }]}>Lesiones</Text>

      {notice && (
        <View style={[styles.noticeBar, { backgroundColor: Brand.greenSoft }]}>
          <Text style={styles.noticeText}>Se aplicará en tu próxima generación de plan.</Text>
        </View>
      )}

      {!hasInjuries && (
        <View style={[styles.card, { backgroundColor: c.backgroundElement }]}>
          <Text style={[styles.cardTitle, { color: c.text }]}>Aún no tienes lesiones registradas</Text>
          <Text style={[styles.muted, { color: c.textSecondary }]}>
            Añade una lesión para que tu plan de entreno evite esa zona.
          </Text>
        </View>
      )}

      {hasInjuries &&
        injuries.map((injury) => (
          <View key={injury.id} style={[styles.card, styles.row, { backgroundColor: c.backgroundElement }]}>
            <View style={styles.rowInfo}>
              <Text style={[styles.cardTitle, { color: c.text }]}>{areaLabel(injury.area)}</Text>
              {injury.note && <Text style={[styles.muted, { color: c.textSecondary }]}>{injury.note}</Text>}
            </View>
            <Pressable onPress={() => remove(injury.id)} disabled={busy}>
              {deletingId === injury.id ? (
                <ActivityIndicator color={Brand.greenDeep} />
              ) : (
                <Text style={[styles.removeText, busy && styles.removeTextDisabled]}>Eliminar</Text>
              )}
            </Pressable>
          </View>
        ))}

      <View style={[styles.card, { backgroundColor: c.backgroundElement }]}>
        <Text style={[styles.cardTitle, { color: c.text }]}>Añadir lesión</Text>
        <OptionGroup label="Zona" options={INJURY_AREAS} value={area} onChange={setArea} />
        <Field label="Nota (opcional)" value={note} onChangeText={setNote} />
        {error && <Text style={styles.error}>{error}</Text>}
        <Button label="Añadir lesión" onPress={submit} loading={saving} disabled={!area || busy} />
      </View>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  centerPadded: { padding: 24, gap: 12 },
  container: { padding: 20, gap: 16, paddingTop: 60 },
  h1: { fontSize: 32, fontWeight: '800', letterSpacing: -0.5 },
  card: { borderRadius: 20, padding: 18, gap: 12 },
  row: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' },
  rowInfo: { gap: 4, flexShrink: 1 },
  cardTitle: { fontSize: 18, fontWeight: '700' },
  muted: { fontSize: 14, lineHeight: 20 },
  error: { fontSize: 13, color: '#d14343' },
  removeText: { fontSize: 14, fontWeight: '700', color: '#d14343' },
  removeTextDisabled: { opacity: 0.4 },
  noticeBar: { borderRadius: 14, padding: 14 },
  noticeText: { color: Brand.greenDeep, fontSize: 13, fontWeight: '600' },
});
