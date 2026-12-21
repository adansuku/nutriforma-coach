import { useRouter } from 'expo-router';
import { StyleSheet, Text } from 'react-native';
import { PageTitle } from '@/components/page-title';
import { Button } from '@/components/ui/button';
import { Type } from '@/constants/theme';
import { AuthShell } from '@/features/auth/auth-shell';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useGoBack } from '@/hooks/use-go-back';

// Unknown address (a mistyped web URL or an old deep link), in the app's
// language: says what happened and offers both ways out (A29). «Volver» goes
// to the previous screen, or home when the address was opened directly.
export default function NotFound() {
  const c = useColors();
  const router = useRouter();
  const goBack = useGoBack('/');

  return (
    <AuthShell subtitle={t('notfound.title')}>
      <PageTitle segments={['+not-found']} />
      <Text style={[styles.body, { color: c.inkMuted }]}>{t('notfound.body')}</Text>
      <Button label={t('notfound.home')} onPress={() => router.replace('/')} fullWidth />
      <Button label={t('notfound.back')} variant="tertiary" onPress={goBack} fullWidth />
    </AuthShell>
  );
}

const styles = StyleSheet.create({
  body: { ...Type.body, textAlign: 'center' },
});
