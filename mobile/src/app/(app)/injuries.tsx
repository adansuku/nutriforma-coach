import { useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import * as injuriesApi from '@/api/injuries';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { ConfirmBlock } from '@/components/ui/confirm-block';
import { EmptyState } from '@/components/ui/empty-state';
import { ErrorState } from '@/components/ui/error-state';
import { Field } from '@/components/ui/field';
import { InlineNotice } from '@/components/ui/inline-notice';
import { OptionGroup } from '@/components/ui/option-group';
import { ScreenHeader } from '@/components/ui/screen-header';
import { SettingsSection } from '@/components/ui/settings-section';
import { SkeletonList } from '@/components/ui/skeleton';
import { TextButton } from '@/components/ui/text-button';
import { Spacing, Type } from '@/constants/theme';
import { INJURY_AREAS } from '@/constants/profile-options';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useResource } from '@/hooks/use-resource';

function areaLabel(area: string) {
  return INJURY_AREAS.find((o) => o.value === area)?.label ?? area;
}

// Injuries of the profile (NUTRI-022). Saving and deleting update the list
// with the server's answer first and then reload it in the background: a
// failed reload keeps the list on screen and is never reported as a failed
// save (NUTRI-118), so a retry cannot create the same injury twice.
export default function Injuries() {
  const c = useColors();
  const injuries = useResource(() => injuriesApi.listInjuries(), []);

  const [area, setArea] = useState<string | null>(null);
  const [note, setNote] = useState('');
  const [saving, setSaving] = useState(false);
  const [saveError, setSaveError] = useState<string | null>(null);
  const [confirmingId, setConfirmingId] = useState<string | null>(null);
  const [deleting, setDeleting] = useState(false);
  const [deleteError, setDeleteError] = useState<string | null>(null);
  const [saved, setSaved] = useState(false);

  const busy = saving || deleting;

  const submit = async () => {
    if (!area || busy) return;
    setSaving(true);
    setSaveError(null);
    setSaved(false);
    let created: injuriesApi.Injury;
    try {
      created = await injuriesApi.createInjury({ area, note: note.trim() || undefined });
    } catch {
      setSaveError(t('injuries.saveError'));
      setSaving(false);
      return;
    }
    injuries.setData((list) => [...(list ?? []).filter((i) => i.id !== created.id), created]);
    setArea(null);
    setNote('');
    setSaved(true);
    setSaving(false);
    injuries.reload();
  };

  const remove = async (id: string) => {
    if (busy) return;
    setDeleting(true);
    setDeleteError(null);
    setSaved(false);
    try {
      await injuriesApi.deleteInjury(id);
    } catch {
      setDeleteError(t('injuries.deleteError'));
      setDeleting(false);
      return;
    }
    injuries.setData((list) => (list ?? []).filter((i) => i.id !== id));
    setConfirmingId(null);
    setSaved(true);
    setDeleting(false);
    injuries.reload();
  };

  const cancelDelete = () => {
    setConfirmingId(null);
    setDeleteError(null);
  };

  const content = () => {
    // One skeleton, announced once: the rows of the list.
    if (injuries.status === 'loading') return <SkeletonList rows={3} />;
    if (injuries.status === 'error') return <ErrorState kind={injuries.kind} onRetry={injuries.reload} />;

    const list = injuries.data ?? [];
    const confirming = list.find((injury) => injury.id === confirmingId) ?? null;

    return (
      <>
        {saved ? <InlineNotice tone="success" message={t('injuries.notice')} /> : null}

        {list.length === 0 ? (
          <EmptyState icon="medkit-outline" title={t('injuries.emptyTitle')} message={t('injuries.emptyBody')} />
        ) : (
          <SettingsSection title={t('injuries.listTitle')}>
            {list.map((injury) => (
              <View key={injury.id} style={styles.row}>
                <View style={styles.rowText}>
                  <Text style={[styles.rowLabel, { color: c.ink }]}>{areaLabel(injury.area)}</Text>
                  {injury.note ? <Text style={[styles.muted, { color: c.inkMuted }]}>{injury.note}</Text> : null}
                </View>
                <TextButton
                  label={t('injuries.delete')}
                  accessibilityLabel={t('injuries.deleteLabel', { area: areaLabel(injury.area) })}
                  tone="danger"
                  onPress={() => {
                    setDeleteError(null);
                    setConfirmingId(injury.id);
                  }}
                  disabled={busy}
                />
              </View>
            ))}
          </SettingsSection>
        )}

        {confirming ? (
          <ConfirmBlock
            title={t('injuries.deleteTitle', { area: areaLabel(confirming.area) })}
            message={t('injuries.deleteBody')}
            confirmLabel={t('injuries.deleteConfirm')}
            onConfirm={() => remove(confirming.id)}
            onCancel={cancelDelete}
            busy={deleting}
            error={deleteError}
          />
        ) : null}

        <Card title={t('injuries.add')}>
          <OptionGroup label={t('injuries.areaLabel')} options={INJURY_AREAS} value={area} onChange={setArea} onSurface />
          <Field label={t('injuries.noteLabel')} value={note} onChangeText={setNote} onSurface />
          {saveError ? <InlineNotice tone="danger" message={saveError} /> : null}
          <Button label={t('injuries.add')} onPress={submit} loading={saving} disabled={!area || busy} fullWidth />
        </Card>
      </>
    );
  };

  // The header stays in every state, so «back» is always there (A7).
  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('injuries.title')} />
      <ScrollView contentContainerStyle={styles.container} keyboardShouldPersistTaps="handled">
        {content()}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.two, paddingBottom: Spacing.five, gap: Spacing.three },
  row: {
    minHeight: 56,
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.three,
    paddingLeft: Spacing.three,
    paddingRight: Spacing.two,
    paddingVertical: Spacing.two,
  },
  rowText: { flex: 1, gap: Spacing.half },
  rowLabel: Type.bodyMedium,
  muted: Type.secondary,
});
