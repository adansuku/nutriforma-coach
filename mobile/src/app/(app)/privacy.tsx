import { useRouter } from 'expo-router';
import { useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { deleteAccount, exportAccountData } from '@/api/account';
import { errorMessage } from '@/api/client';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { ConfirmBlock } from '@/components/ui/confirm-block';
import { Field } from '@/components/ui/field';
import { InlineNotice } from '@/components/ui/inline-notice';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { SettingRow, SettingsSection } from '@/components/ui/settings-section';
import { Spacing, Type } from '@/constants/theme';
import { clearAcceptance } from '@/features/legal/legal';
import { clearExports, shareExport } from '@/features/privacy/share-export';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

// Privacy and data (NUTRI-034): export everything the app holds, or delete the
// account for good. Reachable from Perfil («Avisos y privacidad») and from
// Aviso legal; without history back goes to Perfil (A51). Deleting follows the
// one destructive pattern (A55): a danger row opens the password and a
// ConfirmBlock in place.
export default function PrivacyScreen() {
  const c = useColors();
  const router = useRouter();
  const { user, signOut } = useAuth();

  const [exporting, setExporting] = useState(false);
  const [exportError, setExportError] = useState<string | null>(null);
  const [confirming, setConfirming] = useState(false);
  const [password, setPassword] = useState('');
  const [passwordMissing, setPasswordMissing] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const [deleteError, setDeleteError] = useState<string | null>(null);

  const doExport = async () => {
    setExportError(null);
    setExporting(true);
    try {
      await shareExport(await exportAccountData(), t('privacy.exportShareTitle'));
    } catch (e) {
      setExportError(errorMessage(e));
    } finally {
      setExporting(false);
    }
  };

  const doDelete = async () => {
    if (deleting) return;
    if (password.length === 0) {
      setPasswordMissing(true);
      return;
    }
    setDeleteError(null);
    setDeleting(true);
    try {
      await deleteAccount(password);
    } catch (e) {
      // 422 carries the translated reason (wrong password, last owner).
      setDeleteError(errorMessage(e));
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
    setPasswordMissing(false);
    setDeleteError(null);
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('privacy.title')} fallback="/(app)/profile" />
      <ScrollView contentContainerStyle={styles.body} keyboardShouldPersistTaps="handled">
        <Card title={t('privacy.exportTitle')}>
          <Text style={[styles.text, { color: c.inkMuted }]}>{t('privacy.exportBody')}</Text>
          {exportError ? <InlineNotice tone="danger" title={t('privacy.exportError')} message={exportError} /> : null}
          <Button
            label={t('privacy.exportAction')}
            variant="secondary"
            onPress={doExport}
            loading={exporting}
            fullWidth
          />
        </Card>

        <SettingsSection title={t('privacy.deleteTitle')}>
          <SettingRow
            icon="trash-outline"
            label={t('privacy.deleteAction')}
            detail={t('privacy.deleteBody')}
            variant="danger"
            onPress={() => setConfirming(true)}
            trailing={<View />}
          />
        </SettingsSection>

        {confirming ? (
          <Reveal style={styles.confirm}>
            <Field
              label={t('privacy.passwordLabel')}
              value={password}
              onChangeText={(value) => {
                setPassword(value);
                setPasswordMissing(false);
              }}
              secureTextEntry
              autoCapitalize="none"
              returnKeyType="go"
              onSubmitEditing={doDelete}
              error={passwordMissing ? t('privacy.passwordMissing') : null}
            />
            <ConfirmBlock
              title={t('privacy.deleteConfirmTitle')}
              message={t('privacy.deleteWarning')}
              confirmLabel={t('privacy.deleteConfirm')}
              onConfirm={doDelete}
              onCancel={cancel}
              busy={deleting}
              error={deleteError}
            />
          </Reveal>
        ) : null}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  body: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.two, paddingBottom: Spacing.five, gap: Spacing.four },
  text: Type.body,
  confirm: { gap: Spacing.three },
});
