import { useRouter } from 'expo-router';
import { useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { deleteAccount, exportAccountData } from '@/api/account';
import { ApiError } from '@/api/client';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Radius, Spacing, Type } from '@/constants/theme';
import { clearAcceptance } from '@/features/legal/legal';
import { clearExports, shareExport } from '@/features/privacy/share-export';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

// Privacy and data (NUTRI-034): export everything the app holds, or delete the
// account for good. Reachable from Perfil («Avisos y privacidad») and from
// Aviso legal; without history back goes to Perfil (A51).
export default function PrivacyScreen() {
  const c = useColors();
  const router = useRouter();
  const { user, signOut } = useAuth();

  const [exporting, setExporting] = useState(false);
  const [exportError, setExportError] = useState(false);
  const [confirming, setConfirming] = useState(false);
  const [password, setPassword] = useState('');
  const [deleting, setDeleting] = useState(false);
  const [deleteError, setDeleteError] = useState<string | null>(null);

  const doExport = async () => {
    setExportError(false);
    setExporting(true);
    try {
      await shareExport(await exportAccountData(), t('privacy.exportShareTitle'));
    } catch {
      setExportError(true);
    } finally {
      setExporting(false);
    }
  };

  const doDelete = async () => {
    setDeleteError(null);
    setDeleting(true);
    try {
      await deleteAccount(password);
    } catch (e) {
      // 422 carries the translated reason (wrong password, last owner).
      setDeleteError(e instanceof ApiError ? e.message : t('privacy.deleteFailed'));
      setDeleting(false);
      return;
    }
    // The account is gone: wipe what the device kept and end the session
    // (the server-side logout fails for a deleted user, which is fine).
    clearExports();
    if (user?.id) await clearAcceptance(String(user.id));
    await signOut().catch(() => {});
    router.replace('/welcome');
  };

  const cancel = () => {
    setConfirming(false);
    setPassword('');
    setDeleteError(null);
  };

  return (
    <View style={{ flex: 1, backgroundColor: c.background }}>
      <ScreenHeader title={t('privacy.title')} fallback="/(app)/profile" />
      <ScrollView contentContainerStyle={styles.body} keyboardShouldPersistTaps="handled">
        <View style={[styles.card, { backgroundColor: c.surface }]}>
          <Text accessibilityRole="header" style={[styles.heading, { color: c.ink }]}>{t('privacy.exportTitle')}</Text>
          <Text style={[styles.text, { color: c.inkMuted }]}>{t('privacy.exportBody')}</Text>
          {exportError ? (
            <Text accessibilityRole="alert" style={[styles.text, { color: c.danger }]}>{t('privacy.exportError')}</Text>
          ) : null}
          <Button label={t('privacy.exportAction')} variant="secondary" onPress={doExport} loading={exporting} fullWidth />
        </View>

        <View style={[styles.card, { backgroundColor: c.surface }]}>
          <Text accessibilityRole="header" style={[styles.heading, { color: c.ink }]}>{t('privacy.deleteTitle')}</Text>
          <Text style={[styles.text, { color: c.inkMuted }]}>{t('privacy.deleteBody')}</Text>
          {confirming ? (
            <Reveal style={styles.confirm}>
              <Text accessibilityRole="alert" style={[styles.warning, { color: c.danger }]}>{t('privacy.deleteWarning')}</Text>
              <Field
                label={t('privacy.passwordLabel')}
                value={password}
                onChangeText={setPassword}
                secureTextEntry
                autoCapitalize="none"
                onSurface
                returnKeyType="go"
                onSubmitEditing={() => password && doDelete()}
              />
              {deleteError ? (
                <Text accessibilityRole="alert" style={[styles.text, { color: c.danger }]}>{deleteError}</Text>
              ) : null}
              <Button
                label={t('privacy.deleteConfirm')}
                variant="danger"
                onPress={doDelete}
                loading={deleting}
                disabled={password.length === 0}
                fullWidth
              />
              <Button label={t('privacy.cancel')} variant="tertiary" onPress={cancel} disabled={deleting} fullWidth />
            </Reveal>
          ) : (
            <Button label={t('privacy.deleteAction')} variant="danger" onPress={() => setConfirming(true)} fullWidth />
          )}
        </View>
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  body: { padding: Spacing.three, gap: Spacing.three },
  card: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  heading: Type.bodyStrong,
  text: Type.body,
  warning: Type.secondaryStrong,
  confirm: { gap: Spacing.two },
});
