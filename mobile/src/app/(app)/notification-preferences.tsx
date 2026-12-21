import { useEffect, useRef, useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import * as prefsApi from '@/api/notification-preferences';
import { errorMessage } from '@/api/client';
import { ErrorState } from '@/components/ui/error-state';
import { InlineNotice } from '@/components/ui/inline-notice';
import { ScreenHeader } from '@/components/ui/screen-header';
import { SettingsSection } from '@/components/ui/settings-section';
import { Skeleton, SkeletonBlock } from '@/components/ui/skeleton';
import { SwitchControl } from '@/components/ui/switch-control';
import { Radius, Spacing, Type } from '@/constants/theme';
import { isAthleteKind, kindLabel } from '@/features/notices/preferences';
import { useColors } from '@/hooks/use-colors';
import { useResource } from '@/hooks/use-resource';
import { t } from '@/i18n';

type Channel = 'in_app' | 'email';

// Push is not available yet (NUTRI-038): only these channels get a switch.
const CHANNELS: { channel: Channel; label: 'notifprefs.inApp' | 'notifprefs.email'; short: 'notifprefs.inAppShort' | 'notifprefs.emailShort' }[] = [
  { channel: 'in_app', label: 'notifprefs.inApp', short: 'notifprefs.inAppShort' },
  { channel: 'email', label: 'notifprefs.email', short: 'notifprefs.emailShort' },
];

// Width of each switch column, so the column titles sit over their switches.
const COLUMN = 64;

// How long «Guardado» stays under the row after a successful save (C29).
const SAVED_MS = 2500;

// Outcome of the last change, shown under the row it belongs to (A52, C29).
type Feedback = { kind: string; error?: string } | null;

export default function NotificationPreferences() {
  const c = useColors();
  const prefs = useResource(
    () => prefsApi.getNotificationPreferences().then((list) => list.preferences.filter((p) => isAthleteKind(p.kind))),
    [],
    { onFocus: true },
  );
  const [feedback, setFeedback] = useState<Feedback>(null);
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);

  const clearTimer = () => {
    if (timer.current) clearTimeout(timer.current);
    timer.current = null;
  };
  useEffect(() => clearTimer, []);

  const setChannel = (kind: string, channel: Channel, enabled: boolean) => {
    const apply = (value: boolean) => (list: prefsApi.NotificationPreference[] | null) =>
      (list ?? []).map((p) => (p.kind === kind ? { ...p, channels: { ...p.channels, [channel]: value } } : p));

    // Optimistic: flip at once, roll this one switch back if the save fails.
    clearTimer();
    setFeedback(null);
    prefs.setData(apply(enabled));
    prefsApi
      .updateNotificationPreferences([{ kind, channel, enabled }])
      .then(() => {
        // A brief confirmation; it leaves on its own.
        clearTimer();
        setFeedback({ kind });
        timer.current = setTimeout(() => setFeedback(null), SAVED_MS);
      })
      .catch((e) => {
        clearTimer();
        prefs.setData(apply(!enabled));
        setFeedback({ kind, error: errorMessage(e) });
      });
  };

  // The notice goes under the changed row, so it is in view even for the
  // last notice of the list (A52).
  const rowFeedback = (kind: string) => {
    if (feedback?.kind !== kind) return null;
    return (
      <View style={styles.feedback}>
        {feedback.error ? (
          <InlineNotice tone="danger" title={t('notifprefs.saveError')} message={feedback.error} />
        ) : (
          <InlineNotice tone="success" message={t('notifprefs.saved')} />
        )}
      </View>
    );
  };

  const content = () => {
    if (prefs.status === 'loading') {
      return (
        <Skeleton>
          <SkeletonBlock width="70%" onBackground />
          <SkeletonBlock height={56 * 4} radius={Radius.lg} onBackground />
        </Skeleton>
      );
    }
    if (prefs.status === 'error') return <ErrorState kind={prefs.kind} onRetry={prefs.reload} />;

    return (
      <>
        <Text style={[styles.body, { color: c.inkMuted }]}>{t('notifprefs.intro')}</Text>
        {/* Column titles over the two switches of every row (A53). */}
        <View style={styles.columns} importantForAccessibility="no-hide-descendants" accessibilityElementsHidden>
          {CHANNELS.map(({ channel, short }) => (
            <Text key={channel} style={[styles.column, { color: c.inkMuted }]}>
              {t(short)}
            </Text>
          ))}
        </View>
        <SettingsSection>
          {(prefs.data ?? []).map((pref) => (
            <View key={pref.kind} testID={`pref-${pref.kind}`}>
              <View style={styles.row}>
                <Text style={[styles.label, { color: c.ink }]}>{kindLabel(pref.kind)}</Text>
                {/* One 48 px switch per channel, token colours (C22, A50). */}
                {CHANNELS.map(({ channel, label }) => (
                  <View key={channel} style={styles.switchCell}>
                    <SwitchControl
                      label={t('notifprefs.switchLabel', { kind: kindLabel(pref.kind), channel: t(label) })}
                      value={pref.channels[channel] === true}
                      onValueChange={(value) => setChannel(pref.kind, channel, value)}
                    />
                  </View>
                ))}
              </View>
              {rowFeedback(pref.kind)}
            </View>
          ))}
        </SettingsSection>
      </>
    );
  };

  // Header outside the scroll, also while loading or on error (A7, C23).
  // Reached from Perfil and Avisos; without history back goes to Perfil (A51).
  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('notifprefs.title')} fallback="/(app)/profile" />
      <ScrollView contentContainerStyle={styles.container}>{content()}</ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.two, gap: Spacing.three, paddingBottom: Spacing.five },
  body: Type.body,
  // Same right padding as the rows, so each title is centred over its switch.
  columns: { flexDirection: 'row', justifyContent: 'flex-end', paddingRight: Spacing.three, marginBottom: -Spacing.two },
  column: { ...Type.secondaryStrong, width: COLUMN, textAlign: 'center' },
  row: {
    minHeight: 56,
    flexDirection: 'row',
    alignItems: 'center',
    paddingLeft: Spacing.three,
    paddingRight: Spacing.three,
    paddingVertical: Spacing.one,
  },
  label: { ...Type.bodyMedium, flex: 1 },
  switchCell: { width: COLUMN, alignItems: 'center' },
  feedback: { paddingHorizontal: Spacing.two, paddingBottom: Spacing.two },
});
