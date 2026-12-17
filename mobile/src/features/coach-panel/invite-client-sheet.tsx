import { useState } from 'react';
import { Modal, Pressable, ScrollView, StyleSheet, Text, View, useWindowDimensions } from 'react-native';
import { useReducedMotion } from 'react-native-reanimated';
import { inviteClient, type CoachClient } from '@/api/clients';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { Reveal } from '@/components/ui/reveal';
import { TextButton } from '@/components/ui/text-button';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';
import { apiErrorMessage, formatDate, webJoinUrl, webOrigin } from './format';
import { SelectableValue } from './ui';

/** Code, app link and web link of an open invitation, as selectable text. */
export function InviteLinks({ link }: { link: CoachClient }) {
  const c = useColors();
  if (!link.code) return null;

  return (
    <View style={styles.links}>
      <SelectableValue label={t('panel.invite.code')} value={link.code} strong />
      {link.invite_url ? <SelectableValue label={t('panel.invite.appLink')} value={link.invite_url} /> : null}
      <SelectableValue label={t('panel.invite.webLink')} value={webJoinUrl(link.code, webOrigin())} />
      <Text style={[Type.secondary, { color: c.inkMuted }]}>
        {[
          link.email ? t('panel.invite.forEmail', { email: link.email }) : t('panel.invite.anyone'),
          link.expires_at ? t('panel.invite.expires', { date: formatDate(link.expires_at) }) : null,
          t('panel.invite.copyHint'),
        ]
          .filter(Boolean)
          .join(' ')}
      </Text>
    </View>
  );
}

type Props = {
  organizationId: string;
  onClose: () => void;
  onCreated: (link: CoachClient) => void;
};

/**
 * «Invitar cliente»: optional email → create → the code and links to share
 * (no email is sent yet, NUTRI-059). Bottom sheet on phones, dialog on wider
 * screens. Mounted only while open, so its state never leaks between openings.
 */
export function InviteClientSheet({ organizationId, onClose, onCreated }: Props) {
  const c = useColors();
  const { width } = useWindowDimensions();
  const wide = width >= 768;
  const reduceMotion = useReducedMotion();
  const [email, setEmail] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [created, setCreated] = useState<CoachClient | null>(null);

  const submit = async () => {
    if (busy) return;
    setBusy(true);
    setError(null);
    try {
      const link = await inviteClient(organizationId, { email });
      setCreated(link);
      onCreated(link);
    } catch (e) {
      setError(apiErrorMessage(e, 'panel.invite.error'));
    } finally {
      setBusy(false);
    }
  };

  const another = () => {
    setCreated(null);
    setEmail('');
    setError(null);
  };

  return (
    <Modal visible transparent animationType={reduceMotion ? 'none' : wide ? 'fade' : 'slide'} onRequestClose={onClose}>
      <View style={[styles.wrap, wide ? styles.wrapWide : styles.wrapNarrow]}>
        <Pressable
          style={[StyleSheet.absoluteFill, { backgroundColor: c.overlay }]}
          onPress={onClose}
          accessibilityRole="button"
          accessibilityLabel={t('panel.invite.close')}
        />
        <View
          accessibilityViewIsModal
          role="dialog"
          aria-label={t('panel.invite.title')}
          style={[styles.sheet, wide ? styles.sheetWide : styles.sheetNarrow, { backgroundColor: c.background }]}
        >
          <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
            <Text style={[Type.subtitle, { color: c.ink }]} accessibilityRole="header">
              {created ? t('panel.invite.doneTitle') : t('panel.invite.title')}
            </Text>

            {created ? (
              <Reveal style={styles.stack}>
                <Text style={[Type.body, { color: c.inkMuted }]} accessibilityLiveRegion="polite">
                  {t('panel.invite.doneBody')}
                </Text>
                <InviteLinks link={created} />
                <View style={styles.buttons}>
                  <Button label={t('panel.invite.close')} onPress={onClose} />
                  <TextButton label={t('panel.invite.another')} onPress={another} />
                </View>
              </Reveal>
            ) : (
              <>
                <Text style={[Type.body, { color: c.inkMuted }]}>{t('panel.invite.body')}</Text>
                <Field
                  label={t('panel.invite.emailLabel')}
                  value={email}
                  onChangeText={setEmail}
                  autoCapitalize="none"
                  autoComplete="email"
                  keyboardType="email-address"
                  placeholder={t('panel.invite.emailPlaceholder')}
                  onSubmitEditing={submit}
                  autoFocus={wide}
                />
                {error ? (
                  <Text style={[Type.secondaryStrong, { color: c.danger }]} accessibilityRole="alert" accessibilityLiveRegion="polite">
                    {error}
                  </Text>
                ) : null}
                <View style={styles.buttons}>
                  <Button label={t('panel.invite.submit')} onPress={submit} loading={busy} />
                  <TextButton label={t('common.cancel')} tone="muted" onPress={onClose} disabled={busy} />
                </View>
              </>
            )}
          </ScrollView>
        </View>
      </View>
    </Modal>
  );
}

const styles = StyleSheet.create({
  wrap: { flex: 1 },
  wrapWide: { alignItems: 'center', justifyContent: 'center', padding: Spacing.four },
  wrapNarrow: { justifyContent: 'flex-end' },
  sheet: { maxHeight: '90%' },
  sheetWide: { width: '100%', maxWidth: 520, borderRadius: Radius.lg },
  sheetNarrow: { borderTopLeftRadius: Radius.lg, borderTopRightRadius: Radius.lg },
  content: { padding: Spacing.four, gap: Spacing.three },
  stack: { gap: Spacing.three },
  links: { gap: Spacing.three },
  buttons: { flexDirection: 'row', flexWrap: 'wrap', alignItems: 'center', gap: Spacing.two },
});
