import { useEffect, useState } from 'react';
import { useRouter } from 'expo-router';
import { Linking, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useAuth } from '@/auth/context';
import { InlineNotice } from '@/components/ui/inline-notice';
import { ScreenHeader } from '@/components/ui/screen-header';
import { SettingRow, SettingsSection } from '@/components/ui/settings-section';
import { formatDisplayDate, todayIso } from '@/features/goal/dates';
import { LEGAL_URLS, loadAcceptance, type Acceptance } from '@/features/legal/legal';
import { Radius, Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// Permanent home of the medical disclaimer and the legal links (NUTRI-035),
// reachable from Perfil. The links are setting rows like Perfil's (A54): the
// two documents open outside the app and say so; «Privacidad y datos» stays in.
export default function LegalScreen() {
  const c = useColors();
  const router = useRouter();
  const { user } = useAuth();
  const [acceptance, setAcceptance] = useState<Acceptance | null>(null);
  const [linkFailed, setLinkFailed] = useState(false);

  useEffect(() => {
    if (user?.id) loadAcceptance(String(user.id)).then(setAcceptance);
  }, [user?.id]);

  const open = async (url: string) => {
    setLinkFailed(false);
    try {
      await Linking.openURL(url);
    } catch {
      setLinkFailed(true);
    }
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('legal.title')} fallback="/(app)/profile" />
      <ScrollView contentContainerStyle={styles.body}>
        <View style={[styles.card, { backgroundColor: c.surface }]}>
          <Text style={[styles.text, { color: c.ink }]}>{t('legal.disclaimer')}</Text>
        </View>
        {acceptance && (
          <Text style={[styles.muted, { color: c.inkMuted }]}>
            {/* Local calendar day of the acceptance, in the locale's date order. */}
            {t('legal.acceptedOn', { date: formatDisplayDate(todayIso(new Date(acceptance.accepted_at))) })}
          </Text>
        )}
        {linkFailed ? <InlineNotice tone="danger" message={t('legal.linkError')} /> : null}
        <SettingsSection title={t('legal.documents')}>
          <SettingRow
            icon="document-text-outline"
            label={t('legal.terms')}
            onPress={() => open(LEGAL_URLS.terms)}
            external
          />
          <SettingRow
            icon="lock-closed-outline"
            label={t('legal.privacy')}
            onPress={() => open(LEGAL_URLS.privacy)}
            external
          />
          <SettingRow
            icon="shield-checkmark-outline"
            label={t('legal.privacyData')}
            onPress={() => router.push('/(app)/privacy')}
          />
        </SettingsSection>
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  body: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.two, paddingBottom: Spacing.five, gap: Spacing.three },
  card: { borderRadius: Radius.lg, padding: Spacing.three },
  text: Type.body,
  muted: Type.secondary,
});
