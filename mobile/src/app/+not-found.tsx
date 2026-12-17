import { useRouter } from 'expo-router';
import { StyleSheet, Text, View } from 'react-native';
import { PageTitle } from '@/components/page-title';
import { Button } from '@/components/ui/button';
import { Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// Unknown address (a mistyped web URL or deep link), in the app's language.
export default function NotFound() {
  const c = useColors();
  const router = useRouter();

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <PageTitle segments={['+not-found']} />
      <Text style={[styles.title, { color: c.ink }]} accessibilityRole="header">
        {t('notfound.title')}
      </Text>
      <Button label={t('join.goHome')} onPress={() => router.replace('/')} fullWidth />
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, justifyContent: 'center', gap: Spacing.four, padding: 28, width: '100%', maxWidth: 460, alignSelf: 'center' },
  title: { ...Type.title, textAlign: 'center' },
});
