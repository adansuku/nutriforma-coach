import { useFocusEffect } from 'expo-router';
import { useCallback, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Switch, Text, View } from 'react-native';
import * as prefsApi from '@/api/notification-preferences';
import { Button } from '@/components/ui/button';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Radius, Spacing, Type } from '@/constants/theme';
import { isAthleteKind, kindLabel } from '@/features/notices/preferences';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

// Push is not available yet (NUTRI-038): only these channels get a switch.
const CHANNELS: { channel: 'in_app' | 'email'; label: 'notifprefs.inApp' | 'notifprefs.email' }[] = [
  { channel: 'in_app', label: 'notifprefs.inApp' },
  { channel: 'email', label: 'notifprefs.email' },
];

export default function NotificationPreferences() {
  const c = useColors();
  const [prefs, setPrefs] = useState<prefsApi.NotificationPreference[]>([]);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState(false);
  const [saveError, setSaveError] = useState(false);

  const load = useCallback(async () => {
    try {
      const list = await prefsApi.getNotificationPreferences();
      setPrefs(list.preferences.filter((p) => isAthleteKind(p.kind)));
      setLoadError(false);
    } catch {
      setLoadError(true);
    } finally {
      setLoading(false);
    }
  }, []);

  useFocusEffect(useCallback(() => { load(); }, [load]));

  const setChannel = (kind: string, channel: 'in_app' | 'email', enabled: boolean) => {
    const apply = (value: boolean) => (list: prefsApi.NotificationPreference[]) =>
      list.map((p) => (p.kind === kind ? { ...p, channels: { ...p.channels, [channel]: value } } : p));

    // Optimistic: flip at once, roll this one switch back if the save fails.
    setSaveError(false);
    setPrefs(apply(enabled));
    prefsApi.updateNotificationPreferences([{ kind, channel, enabled }]).catch(() => {
      setPrefs(apply(!enabled));
      setSaveError(true);
    });
  };

  // Header outside the scroll, also while loading or on error (A7, C23).
  // Reached from Perfil and Avisos; without history back goes to Perfil (A51).
  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('notifprefs.title')} fallback="/(app)/profile" />
      <ScrollView contentContainerStyle={styles.container}>
        {loading ? (
          <ActivityIndicator color={c.green} style={styles.loader} />
        ) : loadError ? (
          <View style={styles.empty}>
            <Text style={[styles.body, { color: c.inkMuted }]} accessibilityRole="alert">
              {t('notifprefs.loadError')}
            </Text>
            <Button
              label={t('notices.retry')}
              variant="tertiary"
              onPress={() => { setLoading(true); load(); }}
              fullWidth
            />
          </View>
        ) : (
          <Reveal style={styles.list}>
            <Text style={[styles.body, { color: c.inkMuted }]}>{t('notifprefs.intro')}</Text>
            {saveError ? (
              <Text style={[styles.body, { color: c.danger }]} accessibilityRole="alert">
                {t('notifprefs.saveError')}
              </Text>
            ) : null}
            {prefs.map((pref) => (
              <View key={pref.kind} style={[styles.card, { backgroundColor: c.surface }]}>
                <Text style={[styles.kind, { color: c.ink }]}>{kindLabel(pref.kind)}</Text>
                {CHANNELS.map(({ channel, label }) => (
                  <View key={channel} style={styles.switchRow}>
                    <Text style={[styles.body, styles.flex, { color: c.ink }]}>{t(label)}</Text>
                    <Switch
                      value={pref.channels[channel] === true}
                      onValueChange={(value) => setChannel(pref.kind, channel, value)}
                      trackColor={{ false: c.border, true: c.green }}
                      accessibilityLabel={t('notifprefs.switchLabel', { kind: kindLabel(pref.kind), channel: t(label) })}
                    />
                  </View>
                ))}
              </View>
            ))}
          </Reveal>
        )}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: { padding: Spacing.three, gap: Spacing.two, paddingBottom: Spacing.five },
  loader: { marginTop: Spacing.five },
  empty: { alignItems: 'center', gap: Spacing.two, paddingVertical: Spacing.five },
  list: { gap: Spacing.two },
  card: { padding: Spacing.three, borderRadius: Radius.lg, gap: Spacing.one },
  kind: Type.bodyStrong,
  body: Type.body,
  switchRow: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two },
  flex: { flex: 1 },
});
