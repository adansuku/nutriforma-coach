import { useCallback, useEffect, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import * as injuriesApi from '@/api/injuries';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { OptionGroup } from '@/components/ui/option-group';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Brand, Radius, Type } from '@/constants/theme';
import { INJURY_AREAS } from '@/constants/profile-options';
import { t } from '@/i18n';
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
      setError(t('injuries.saveError'));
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
      setError(t('injuries.deleteError'));
    } finally {
      setDeletingId(null);
    }
  };

  // Loading and error keep the header, so «back» is always there (A7).
  if (loading) {
    return (
      <View style={[styles.screen, { backgroundColor: c.background }]}>
        <ScreenHeader title={t('injuries.title')} />
        <View style={styles.center}>
          <ActivityIndicator color={Brand.green} />
        </View>
      </View>
    );
  }

  if (loadError) {
    return (
      <View style={[styles.screen, { backgroundColor: c.background }]}>
        <ScreenHeader title={t('injuries.title')} />
        <View style={[styles.center, styles.centerPadded]}>
          <Text style={[styles.cardTitle, { color: c.ink }]}>{t('injuries.loadErrorTitle')}</Text>
          <Text style={[styles.muted, { color: c.inkMuted }]}>{t('injuries.loadErrorBody')}</Text>
          <Button label={t('injuries.retry')} onPress={() => { setLoading(true); load(); }} />
        </View>
      </View>
    );
  }

  const hasInjuries = injuries.length > 0;

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('injuries.title')} />
      <ScrollView contentContainerStyle={styles.container}>
        {notice && (
          <View style={[styles.noticeBar, { backgroundColor: Brand.greenSoft }]}>
            <Text style={styles.noticeText}>{t('injuries.notice')}</Text>
          </View>
        )}

        {!hasInjuries && (
          <View style={[styles.card, { backgroundColor: c.surface }]}>
            <Text style={[styles.cardTitle, { color: c.ink }]}>{t('injuries.emptyTitle')}</Text>
            <Text style={[styles.muted, { color: c.inkMuted }]}>
              {t('injuries.emptyBody')}
            </Text>
          </View>
        )}

        {hasInjuries &&
          injuries.map((injury) => (
            <View key={injury.id} style={[styles.card, styles.row, { backgroundColor: c.surface }]}>
              <View style={styles.rowInfo}>
                <Text style={[styles.cardTitle, { color: c.ink }]}>{areaLabel(injury.area)}</Text>
                {injury.note && <Text style={[styles.muted, { color: c.inkMuted }]}>{injury.note}</Text>}
              </View>
              <Pressable onPress={() => remove(injury.id)} disabled={busy}>
                {deletingId === injury.id ? (
                  <ActivityIndicator color={Brand.greenText} />
                ) : (
                  <Text style={[styles.removeText, busy && styles.removeTextDisabled]}>{t('injuries.delete')}</Text>
                )}
              </Pressable>
            </View>
          ))}

        <View style={[styles.card, { backgroundColor: c.surface }]}>
          <Text style={[styles.cardTitle, { color: c.ink }]}>{t('injuries.add')}</Text>
          <OptionGroup label={t('injuries.areaLabel')} options={INJURY_AREAS} value={area} onChange={setArea} onSurface />
          <Field label={t('injuries.noteLabel')} value={note} onChangeText={setNote} onSurface />
          {error && <Text style={styles.error}>{error}</Text>}
          <Button label={t('injuries.add')} onPress={submit} loading={saving} disabled={!area || busy} />
        </View>
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  centerPadded: { padding: 24, gap: 12 },
  screen: { flex: 1 },
  container: { padding: 20, gap: 16, paddingBottom: 40 },
  card: { borderRadius: Radius.lg, padding: 18, gap: 12 },
  row: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' },
  rowInfo: { gap: 4, flexShrink: 1 },
  cardTitle: Type.subtitle,
  muted: Type.secondary,
  error: { ...Type.secondary, color: Brand.danger },
  removeText: { ...Type.secondaryStrong, color: Brand.danger },
  removeTextDisabled: { opacity: 0.4 },
  noticeBar: { borderRadius: Radius.md, padding: 14 },
  noticeText: { ...Type.secondaryStrong, color: Brand.greenText },
});
