import { useState } from 'react';
import { ScrollView, StyleSheet, Switch, Text, View } from 'react-native';
import * as prefsApi from '@/api/notification-preferences';
import { errorMessage } from '@/api/client';
import { ErrorState } from '@/components/ui/error-state';
import { InlineNotice } from '@/components/ui/inline-notice';
import { ScreenHeader } from '@/components/ui/screen-header';
import { SettingsSection } from '@/components/ui/settings-section';
import { Skeleton, SkeletonBlock } from '@/components/ui/skeleton';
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

export default function NotificationPreferences() {
  const c = useColors();
  const prefs = useResource(
    () => prefsApi.getNotificationPreferences().then((list) => list.preferences.filter((p) => isAthleteKind(p.kind))),
    [],
    { onFocus: true },
  );
  const [saveError, setSaveError] = useState<string | null>(null);

  const setChannel = (kind: string, channel: Channel, enabled: boolean) => {
    const apply = (value: boolean) => (list: prefsApi.NotificationPreference[] | null) =>
      (list ?? []).map((p) => (p.kind === kind ? { ...p, channels: { ...p.channels, [channel]: value } } : p));

    // Optimistic: flip at once, roll this one switch back if the save fails.
    setSaveError(null);
    prefs.setData(apply(enabled));
    prefsApi.updateNotificationPreferences([{ kind, channel, enabled }]).catch((e) => {
      prefs.setData(apply(!enabled));
      setSaveError(errorMessage(e));
    });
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
        {saveError ? <InlineNotice tone="danger" title={t('notifprefs.saveError')} message={saveError} /> : null}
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
            <View key={pref.kind} style={styles.row}>
              <Text style={[styles.label, { color: c.ink }]}>{kindLabel(pref.kind)}</Text>
              {CHANNELS.map(({ channel, label }) => (
                <View key={channel} style={styles.switchCell}>
                  <Switch
                    value={pref.channels[channel] === true}
                    onValueChange={(value) => setChannel(pref.kind, channel, value)}
                    trackColor={{ false: c.track, true: c.green }}
                    accessibilityLabel={t('notifprefs.switchLabel', { kind: kindLabel(pref.kind), channel: t(label) })}
                  />
                </View>
              ))}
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
    paddingVertical: Spacing.two,
  },
  label: { ...Type.bodyMedium, flex: 1 },
  switchCell: { width: COLUMN, alignItems: 'center' },
});
