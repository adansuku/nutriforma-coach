import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// Minimal landing for the "Empezar entreno" CTA, so the button never leads to a
// dead route. NUTRI-015 replaces it with the real detail (header photo,
// metrics, numbered exercises and substitution).
export default function TrainingDetail() {
  const c = useColors();

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('hoy.workoutTitle')} />
      <ScrollView contentContainerStyle={styles.container}>
        <Text style={[styles.body, { color: c.inkMuted }]}>{t('hoy.workoutDetailSoon')}</Text>
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: { padding: Spacing.three, gap: Spacing.three },
  body: Type.body,
});
