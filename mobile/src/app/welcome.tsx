import { Ionicons } from '@expo/vector-icons';
import { Redirect, useRouter } from 'expo-router';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Radius, Spacing, Type } from '@/constants/theme';
import { t, type Key } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

type Benefit = { icon: keyof typeof Ionicons.glyphMap; title: Key; body: Key };

const BENEFITS: Benefit[] = [
  { icon: 'calendar-outline', title: 'welcome.benefitPlanTitle', body: 'welcome.benefitPlanBody' },
  { icon: 'restaurant-outline', title: 'welcome.benefitFoodTitle', body: 'welcome.benefitFoodBody' },
  { icon: 'pulse-outline', title: 'welcome.benefitAdjustTitle', body: 'welcome.benefitAdjustBody' },
];

// First impression before the auth screen. The ticket asks for a photo; no
// licensed lifestyle asset is documented yet, so the brand mark carries it.
export default function Welcome() {
  const c = useColors();
  const router = useRouter();
  const { user } = useAuth();

  if (user) return <Redirect href="/(app)/plan" />;

  return (
    <ScrollView
      style={{ backgroundColor: c.background }}
      contentContainerStyle={styles.container}
    >
      <View style={styles.hero}>
        <View style={[styles.mark, { backgroundColor: c.green }]}>
          <Text style={[styles.markText, { color: c.onGreen }]}>N</Text>
        </View>
        <Text style={[styles.title, { color: c.ink }]}>{t('welcome.title')}</Text>
        <Text style={[styles.subtitle, { color: c.inkMuted }]}>{t('welcome.subtitle')}</Text>
      </View>

      <View style={styles.benefits}>
        {BENEFITS.map((benefit) => (
          <View key={benefit.title} style={styles.benefit}>
            <View style={[styles.icon, { backgroundColor: c.greenSoft }]}>
              <Ionicons name={benefit.icon} size={22} color={c.greenText} />
            </View>
            <View style={styles.benefitText}>
              <Text style={[styles.benefitTitle, { color: c.ink }]}>{t(benefit.title)}</Text>
              <Text style={[styles.muted, { color: c.inkMuted }]}>{t(benefit.body)}</Text>
            </View>
          </View>
        ))}
      </View>

      <View style={styles.actions}>
        <Button
          label={t('welcome.start')}
          onPress={() => router.push({ pathname: '/login', params: { mode: 'register' } })}
          fullWidth
        />
        <Button
          label={t('welcome.signIn')}
          variant="tertiary"
          onPress={() => router.push('/login')}
          fullWidth
        />
      </View>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: { padding: Spacing.three, paddingTop: Spacing.six, paddingBottom: Spacing.five, gap: Spacing.four },
  hero: { gap: Spacing.two },
  mark: {
    width: 56,
    height: 56,
    borderRadius: Radius.md,
    alignItems: 'center',
    justifyContent: 'center',
  },
  markText: { ...Type.title, fontSize: 26 },
  title: Type.display,
  subtitle: Type.body,
  benefits: { gap: Spacing.three },
  benefit: { flexDirection: 'row', gap: Spacing.two, alignItems: 'flex-start' },
  icon: { width: 40, height: 40, borderRadius: Radius.pill, alignItems: 'center', justifyContent: 'center' },
  benefitText: { flex: 1, gap: Spacing.half },
  benefitTitle: Type.bodyStrong,
  muted: Type.secondary,
  actions: { gap: Spacing.two },
});
