import { Ionicons } from '@expo/vector-icons';
import { useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import type { CoachLink } from '@/api/coach';
import { Button } from '@/components/ui/button';
import { Reveal } from '@/components/ui/reveal';
import { TextButton } from '@/components/ui/text-button';
import { Radius, Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { CoachAvatar } from './invitation-card';
import { coachDisplayName, formatSince } from './invitation';

type Props = {
  coach: CoachLink;
  /** Opens the thread with the coach (A59). */
  onWrite: () => void;
  onUnlink: () => void;
  unlinking?: boolean;
  error?: string | null;
};

// Active coach link: who, which organization, since when, who prepares the
// plans, a way to write to them, and the "leave" action behind an inline confirmation step (no native
// alert: it does not exist on web and breaks the visual language).
export function CoachCard({ coach, onWrite, onUnlink, unlinking, error }: Props) {
  const c = useColors();
  const [confirming, setConfirming] = useState(false);
  const since = formatSince(coach.since);
  const name = coachDisplayName(coach.coach_name);

  return (
    <View style={[styles.card, { backgroundColor: c.surface }]}>
      <View style={styles.header}>
        <CoachAvatar name={name} />
        <View style={styles.headerText}>
          <Text style={[styles.title, { color: c.ink }]} accessibilityRole="header">
            {name}
          </Text>
          <Text style={[styles.muted, { color: c.inkMuted }]}>{coach.organization_name}</Text>
        </View>
      </View>

      {since ? <Text style={[styles.muted, { color: c.inkMuted }]}>{since}</Text> : null}

      <View style={[styles.note, { backgroundColor: c.greenSoft }]}>
        <Ionicons
          name={coach.engine_plans ? 'sync-outline' : 'clipboard-outline'}
          size={20}
          color={c.greenText}
        />
        <Text style={[styles.noteText, { color: c.greenText }]}>
          {coach.engine_plans ? t('coach.enginePlans') : t('coach.managedPlans')}
        </Text>
      </View>

      <Button label={t('coach.write')} variant="secondary" onPress={onWrite} fullWidth />

      {confirming ? (
        <Reveal style={[styles.confirm, { borderColor: c.border }]}>
          <Text style={[styles.confirmTitle, { color: c.ink }]} accessibilityRole="header">
            {t('coach.unlinkConfirmTitle', { name })}
          </Text>
          <Text style={[styles.muted, { color: c.inkMuted }]}>{t('coach.unlinkConfirmBody')}</Text>
          {error ? (
            <Text style={[styles.strong, { color: c.danger }]} accessibilityRole="alert" accessibilityLiveRegion="polite">
              {error}
            </Text>
          ) : null}
          <Button label={t('coach.unlinkConfirm')} variant="secondary" onPress={onUnlink} loading={unlinking} fullWidth />
          <TextButton
            label={t('common.cancel')}
            tone="muted"
            onPress={() => setConfirming(false)}
            disabled={unlinking}
          />
        </Reveal>
      ) : (
        <TextButton label={t('coach.unlink')} tone="danger" onPress={() => setConfirming(true)} />
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  card: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.three },
  header: { flexDirection: 'row', alignItems: 'center', gap: Spacing.three },
  headerText: { flex: 1, gap: Spacing.half },
  title: Type.subtitle,
  muted: Type.secondary,
  strong: Type.secondaryStrong,
  note: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    borderRadius: Radius.md,
    padding: Spacing.three,
  },
  noteText: { ...Type.secondaryStrong, flex: 1 },
  confirm: { gap: Spacing.two, borderTopWidth: 1, paddingTop: Spacing.three },
  confirmTitle: Type.bodyStrong,
});
