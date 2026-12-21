import { useLocalSearchParams, useRouter } from 'expo-router';
import { useRef, useState } from 'react';
import { errorMessage } from '@/api/client';
import { requestPasswordReset } from '@/api/auth';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { InlineNotice } from '@/components/ui/inline-notice';
import { TextButton } from '@/components/ui/text-button';
import { AuthShell } from '@/features/auth/auth-shell';
import { firstParam } from '@/features/auth/params';
import { t } from '@/i18n';

// Asks for the password reset email (NUTRI-033). The confirmation is neutral:
// it never tells whether the email has an account.
export default function ForgotPassword() {
  const router = useRouter();
  // `code` is the client invitation login was holding; it goes back with the user.
  const params = useLocalSearchParams<{ email?: string | string[]; code?: string | string[] }>();
  const code = firstParam(params.code);

  const [email, setEmail] = useState(firstParam(params.email));
  const [emailError, setEmailError] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const [sent, setSent] = useState(false);
  // A ref, not `loading`: two Enter presses can land before the re-render.
  const inFlight = useRef(false);

  const submit = async () => {
    if (inFlight.current) return;
    setError(null);
    const address = email.trim();
    // The server answers the same to a malformed email, so a typo is caught here.
    if (!/^\S+@\S+$/.test(address)) {
      setEmailError(t('password.emailInvalid'));
      return;
    }
    setEmailError(null);
    inFlight.current = true;
    setLoading(true);
    try {
      await requestPasswordReset(address);
      setSent(true);
    } catch (e) {
      // A 429 or the offline/timeout hint, as the client words it.
      setError(errorMessage(e));
    } finally {
      inFlight.current = false;
      setLoading(false);
    }
  };

  const backToSignIn = () => router.dismissTo(code ? { pathname: '/login', params: { code } } : '/login');

  return (
    <AuthShell subtitle={t('password.forgotTitle')}>
      {sent ? (
        <>
          <InlineNotice tone="success" title={t('password.sentTitle')} message={t('password.sentBody')} />
          <Button label={t('password.backToSignIn')} onPress={backToSignIn} fullWidth />
          <TextButton label={t('password.tryAgain')} onPress={() => setSent(false)} />
        </>
      ) : (
        <>
          <Field
            label={t('login.email')}
            value={email}
            onChangeText={(value) => { setEmail(value); setEmailError(null); }}
            error={emailError}
            autoCapitalize="none"
            autoCorrect={false}
            autoComplete="email"
            keyboardType="email-address"
            placeholder={t('login.emailPlaceholder')}
            returnKeyType="go"
            onSubmitEditing={submit}
          />
          {error && <InlineNotice tone="danger" message={error} />}
          <Button
            label={t('password.sendLink')}
            accessibilityHint={t('password.sendLinkHint')}
            onPress={submit}
            loading={loading}
            fullWidth
          />
          <TextButton label={t('password.backToSignIn')} onPress={backToSignIn} />
        </>
      )}
    </AuthShell>
  );
}
