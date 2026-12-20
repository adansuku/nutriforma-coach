import { useLocalSearchParams, useRouter } from 'expo-router';
import { useRef, useState } from 'react';
import type { TextInput } from 'react-native';
import { ApiError } from '@/api/client';
import { resetPassword } from '@/api/auth';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { TextButton } from '@/components/ui/text-button';
import { AuthError, AuthNotice, AuthShell } from '@/features/auth/auth-shell';
import { firstParam } from '@/features/auth/params';
import { t } from '@/i18n';

// Same minimum as the backend (Devise `password_length`).
const MIN_PASSWORD_LENGTH = 6;

type FormError = { at: 'password' | 'confirmation' | 'form'; message: string; offerNewLink?: boolean };

// Landing of the link in the password reset email (NUTRI-033): the web build
// (/reset-password?token=...) or the app (nutriforma://reset-password?token=...).
export default function ResetPassword() {
  const router = useRouter();
  const params = useLocalSearchParams<{ token?: string | string[] }>();
  const token = firstParam(params.token);

  if (!token) {
    return (
      <AuthShell subtitle={t('password.resetTitle')}>
        <AuthNotice tone="neutral" title={t('password.noTokenTitle')} body={t('password.noTokenBody')} />
        <Button label={t('password.newLink')} onPress={() => router.replace('/forgot-password')} fullWidth />
        <TextButton label={t('password.backToSignIn')} onPress={() => router.dismissTo('/login')} />
      </AuthShell>
    );
  }
  // Keyed: opening a newer link while this screen is mounted starts over.
  return <ResetPasswordForm key={token} token={token} />;
}

function ResetPasswordForm({ token }: { token: string }) {
  const router = useRouter();
  const { endSession } = useAuth();

  const [password, setPassword] = useState('');
  const [confirmation, setConfirmation] = useState('');
  const [error, setError] = useState<FormError | null>(null);
  const [loading, setLoading] = useState(false);
  const [done, setDone] = useState(false);

  const confirmationRef = useRef<TextInput>(null);
  // A ref, not `loading`: two Enter presses can land before the re-render.
  const inFlight = useRef(false);

  const submit = async () => {
    if (inFlight.current) return;
    if (password.length < MIN_PASSWORD_LENGTH) {
      setError({ at: 'password', message: t('password.tooShort', { min: MIN_PASSWORD_LENGTH }) });
      return;
    }
    if (password !== confirmation) {
      setError({ at: 'confirmation', message: t('password.mismatch') });
      return;
    }
    inFlight.current = true;
    setError(null);
    setLoading(true);
    try {
      await resetPassword(token, password);
      await endSession();
      setDone(true);
    } catch (e) {
      setError(
        e instanceof ApiError
          ? { at: 'form', message: e.message, offerNewLink: e.status === 422 }
          : { at: 'form', message: t('login.connectionError') },
      );
    } finally {
      inFlight.current = false;
      setLoading(false);
    }
  };

  const messageAt = (at: FormError['at']) => (error?.at === at ? error.message : null);
  const formError = messageAt('form');

  if (done) {
    return (
      <AuthShell subtitle={t('password.resetTitle')}>
        <AuthNotice title={t('password.doneTitle')} body={t('password.doneBody')} />
        <Button label={t('login.signIn')} onPress={() => router.dismissTo('/login')} fullWidth />
      </AuthShell>
    );
  }

  return (
    <AuthShell subtitle={t('password.resetTitle')}>
      <Field
        label={t('password.new')}
        value={password}
        onChangeText={(value) => { setPassword(value); setError(null); }}
        error={messageAt('password')}
        secureTextEntry
        autoCapitalize="none"
        autoComplete="new-password"
        placeholder={t('password.newPlaceholder', { min: MIN_PASSWORD_LENGTH })}
        returnKeyType="next"
        submitBehavior="submit"
        onSubmitEditing={() => confirmationRef.current?.focus()}
      />
      <Field
        label={t('password.repeat')}
        value={confirmation}
        onChangeText={(value) => { setConfirmation(value); setError(null); }}
        error={messageAt('confirmation')}
        secureTextEntry
        autoCapitalize="none"
        autoComplete="new-password"
        ref={confirmationRef}
        returnKeyType="go"
        onSubmitEditing={submit}
      />
      {formError && <AuthError>{formError}</AuthError>}
      <Button label={t('password.save')} onPress={submit} loading={loading} fullWidth />
      {error?.offerNewLink && (
        <TextButton label={t('password.newLink')} onPress={() => router.replace('/forgot-password')} />
      )}
      {/* Always there: whoever opened the link by mistake has a way out (A20). */}
      <TextButton label={t('password.backToSignIn')} onPress={() => router.dismissTo('/login')} />
    </AuthShell>
  );
}
