import { useEffect, useState } from 'react';
import { useRouter } from 'expo-router';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { ScreenHeader } from '@/components/ui/screen-header';
import { LegalLinks } from '@/features/legal/legal-links';
import { loadAcceptance, type Acceptance } from '@/features/legal/legal';
import { Radius, Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// Permanent home of the medical disclaimer and the legal links (NUTRI-035),
// reachable from Perfil.
export default function LegalScreen() {
  const c = useColors();
  const router = useRouter();
  const { user } = useAuth();
  const [acceptance, setAcceptance] = useState<Acceptance | null>(null);

  useEffect(() => {
    if (user?.id) loadAcceptance(String(user.id)).then(setAcceptance);
  }, [user?.id]);

  return (
    <View style={{ flex: 1, backgroundColor: c.background }}>
      <ScreenHeader title={t('legal.title')} fallback="/(app)/profile" />
      <ScrollView contentContainerStyle={styles.body}>
        <View style={[styles.card, { backgroundColor: c.surface }]}>
          <Text style={[styles.text, { color: c.ink }]}>{t('legal.disclaimer')}</Text>
        </View>
        {acceptance && (
          <Text style={[styles.muted, { color: c.inkMuted }]}>
            {t('legal.acceptedOn', { date: new Date(acceptance.accepted_at).toLocaleDateString('es') })}
          </Text>
        )}
        <LegalLinks />
        <Button label={t('legal.privacyData')} variant="tertiary" onPress={() => router.push('/(app)/privacy')} fullWidth />
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  body: { padding: Spacing.three, gap: Spacing.three },
  card: { borderRadius: Radius.lg, padding: Spacing.three },
  text: Type.body,
  muted: Type.secondary,
});
