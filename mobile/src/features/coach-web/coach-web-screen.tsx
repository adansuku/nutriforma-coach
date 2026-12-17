import { Ionicons } from '@expo/vector-icons';
import { Redirect, useRouter } from 'expo-router';
import { useState } from 'react';
import { ActivityIndicator, Linking, ScrollView, StyleSheet, Text, View } from 'react-native';
import { API_BASE } from '@/api/client';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Reveal } from '@/components/ui/reveal';
import { Brand, Radius, Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// The backoffice is served by the same Rails app as the API.
const ADMIN_URL = `${API_BASE}/admin`;

// What a coach account sees in the app (NUTRI-074): the app is athlete-only,
// so it points to the web panel and offers to sign out. Never the onboarding
// form or the athlete plan.
export function CoachWebScreen() {
  const c = useColors();
  const router = useRouter();
  const { user, loading, signOut } = useAuth();
  // While signing out the user goes null before we navigate to welcome; this
  // keeps the guest guard below from racing it to /login.
  const [leaving, setLeaving] = useState(false);

  if (loading || leaving) {
    return (
      <View style={[styles.center, { backgroundColor: c.background }]}>
        <ActivityIndicator color={Brand.green} />
      </View>
    );
  }

  if (!user) return <Redirect href="/login" />;
  if (user.role !== 'coach') return <Redirect href="/" />;

  // A failed open (no browser, user cancels) leaves the coach on this screen
  // with the address visible; nothing to recover.
  const openPanel = () => {
    Linking.openURL(ADMIN_URL).catch(() => {});
  };

  const doSignOut = async () => {
    setLeaving(true);
    try {
      await signOut();
      router.replace('/welcome');
    } catch {
      setLeaving(false);
    }
  };

  return (
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={styles.container}>
      <Reveal style={styles.content}>
        <View style={[styles.icon, { backgroundColor: c.greenSoft }]}>
          <Ionicons name="desktop-outline" size={28} color={c.greenText} />
        </View>

        <View style={styles.copy}>
          <Text style={[styles.eyebrow, { color: c.greenText }]}>{t('coachweb.eyebrow')}</Text>
          <Text accessibilityRole="header" style={[styles.title, { color: c.ink }]}>
            {t('coachweb.title')}
          </Text>
          <Text style={[styles.body, { color: c.inkMuted }]}>{t('coachweb.body')}</Text>
        </View>

        <View style={[styles.url, { backgroundColor: c.surface, borderColor: c.border }]}>
          <Text style={[styles.urlLabel, { color: c.inkMuted }]}>{t('coachweb.urlLabel')}</Text>
          <Text selectable style={[styles.urlText, { color: c.ink }]}>
            {ADMIN_URL}
          </Text>
        </View>

        <View style={styles.actions}>
          <Button
            label={t('coachweb.open')}
            accessibilityHint={t('coachweb.openHint')}
            onPress={openPanel}
            fullWidth
          />
          <Button label={t('coachweb.signOut')} variant="tertiary" onPress={doSignOut} fullWidth />
        </View>
      </Reveal>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  container: {
    flexGrow: 1,
    justifyContent: 'center',
    padding: Spacing.three,
    paddingTop: Spacing.six,
    paddingBottom: Spacing.five,
  },
  // Readable column on tablets and desktop web.
  content: { width: '100%', maxWidth: 480, alignSelf: 'center', gap: Spacing.four },
  icon: {
    width: 56,
    height: 56,
    borderRadius: Radius.md,
    alignItems: 'center',
    justifyContent: 'center',
  },
  copy: { gap: Spacing.two },
  eyebrow: Type.label,
  title: Type.title,
  body: Type.body,
  url: { borderWidth: 1, borderRadius: Radius.md, padding: Spacing.three, gap: Spacing.one },
  urlLabel: Type.label,
  urlText: Type.bodyMedium,
  actions: { gap: Spacing.two },
});
