import { useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import { previewClientInvitation, type InvitationPreview } from '@/api/coach';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { Reveal } from '@/components/ui/reveal';
import { TextButton } from '@/components/ui/text-button';
import { Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { InvitationCard } from './invitation-card';
import { coachDisplayName, coachErrorMessage, isValidInvitationCode, normalizeInvitationCode } from './invitation';

type Props = {
  userEmail?: string;
  accept: (code: string) => void;
  acceptingCode: string | null;
  errorFor: (code: string) => string | null;
};

// Enter an 8-character code (or paste the invite link), preview who invites
// and accept. The preview step avoids joining the wrong coach by a typo.
export function CodeForm({ userEmail, accept, acceptingCode, errorFor }: Props) {
  const c = useColors();
  const [value, setValue] = useState('');
  const [checking, setChecking] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [preview, setPreview] = useState<(InvitationPreview & { code: string }) | null>(null);

  const check = async () => {
    if (checking) return;
    const code = normalizeInvitationCode(value);
    if (!isValidInvitationCode(code)) {
      setError(t('coach.codeInvalid'));
      return;
    }
    setError(null);
    setChecking(true);
    try {
      const result = await previewClientInvitation(code);
      setPreview({ ...result, code });
    } catch (e) {
      setError(coachErrorMessage(e, 'coach.previewError'));
    } finally {
      setChecking(false);
    }
  };

  const reset = () => {
    setPreview(null);
    setValue('');
    setError(null);
  };

  if (preview) {
    return (
      <Reveal>
        <InvitationCard
          coachName={coachDisplayName(preview.coach_name)}
          organizationName={preview.organization_name}
          email={preview.email}
          status={preview.status}
          viewerRelation={preview.viewer_relation}
          expiresAt={preview.expires_at}
          userEmail={userEmail}
          onAccept={() => accept(preview.code)}
          accepting={acceptingCode === preview.code}
          disabled={acceptingCode !== null}
          error={errorFor(preview.code)}
        >
          <TextButton label={t('coach.otherCode')} tone="muted" onPress={reset} disabled={acceptingCode !== null} />
        </InvitationCard>
      </Reveal>
    );
  }

  return (
    <View style={styles.form}>
      <Field
        label={t('coach.codeLabel')}
        value={value}
        onChangeText={(text) => {
          setValue(text.toUpperCase());
          if (error) setError(null);
        }}
        autoCapitalize="characters"
        autoCorrect={false}
        autoComplete="off"
        returnKeyType="go"
        onSubmitEditing={check}
        placeholder={t('coach.codePlaceholder')}
        // The card is a surface: the field takes the background so it reads
        // as an empty box, not as text already typed (A58).
        onSurface
        // The field announces its own error; the format hint only without one.
        error={error}
        {...(error ? {} : { accessibilityHint: t('coach.codeHint') })}
      />
      <Text style={[styles.hint, { color: c.inkMuted }]}>{t('coach.codeHint')}</Text>
      <Button label={t('coach.checkCode')} onPress={check} loading={checking} disabled={value.trim() === ''} fullWidth />
    </View>
  );
}

const styles = StyleSheet.create({
  form: { gap: Spacing.two },
  hint: Type.secondary,
});
