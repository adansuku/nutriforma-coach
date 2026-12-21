import { useLocalSearchParams, useRouter } from 'expo-router';
import { useRef, useState } from 'react';
import { StyleSheet, Text, TextInput, View } from 'react-native';
import { errorMessage } from '@/api/client';
import { useAuth } from '@/auth/context';
import { AuthShell } from '@/features/auth/auth-shell';
import { MIN_PASSWORD_LENGTH } from '@/features/auth/password';
import { PasswordField } from '@/features/auth/password-field';
import { Checkbox } from '@/components/ui/checkbox';
import { InlineNotice } from '@/components/ui/inline-notice';
import { LegalLinks } from '@/features/legal/legal-links';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { TextButton } from '@/components/ui/text-button';
import { Radius, Spacing, Type } from '@/constants/theme';
import { isValidInvitationCode, normalizeInvitationCode } from '@/features/coach/invitation';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

export default function Login() {
  const router = useRouter();
  const params = useLocalSearchParams<{ mode?: string; code?: string }>();
  // Client invitation carried from /join/<code> (NUTRI-044).
  const rawCode = normalizeInvitationCode(String(params.code ?? ''));
  const invitationCode = isValidInvitationCode(rawCode) ? rawCode : undefined;
  const { signIn, signUp } = useAuth();
  const c = useColors();

  const [mode, setMode] = useState<'login' | 'register'>(params.mode === 'register' ? 'register' : 'login');
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [consent, setConsent] = useState(false);
  const [loading, setLoading] = useState(false);

  const emailRef = useRef<TextInput>(null);
  const passwordRef = useRef<TextInput>(null);
  // A ref, not `loading`: two Enter presses can land before the re-render.
  const inFlight = useRef(false);

  const submit = async () => {
    if (inFlight.current) return;
    if (mode === 'register' && !consent) {
      setError(t('login.consentRequired'));
      return;
    }
    inFlight.current = true;
    setError(null);
    setLoading(true);
    try {
      if (mode === 'register') {
        // With a code the backend registers and accepts the invitation at once.
        await signUp(email.trim(), password, name.trim(), invitationCode);
      } else {
        await signIn(email.trim(), password);
        if (invitationCode) {
          // Back to the invitation so the existing account can accept it.
          router.replace({ pathname: '/join/[code]', params: { code: invitationCode } });
          return;
        }
      }
      // Let the entry gate decide: onboarding (no profile) or the app.
      router.replace('/');
    } catch (e) {
      // Offline and timeout come with what to do (ApiError.message).
      setError(errorMessage(e));
    } finally {
      inFlight.current = false;
      setLoading(false);
    }
  };

  const openForgotPassword = () => {
    const typed = email.trim();
    router.push({
      pathname: '/forgot-password',
      params: { ...(typed && { email: typed }), ...(invitationCode && { code: invitationCode }) },
    });
  };

  return (
    <AuthShell subtitle={mode === 'login' ? t('login.welcomeBack') : t('login.createAccount')} backFallback="/welcome">
      {invitationCode ? (
        <View style={[styles.invitation, { backgroundColor: c.greenSoft }]}>
          <Text style={[styles.invitationCode, { color: c.greenText }]}>
            {t('login.invitationCode', { code: invitationCode })}
          </Text>
          <Text style={[styles.invitationText, { color: c.greenText }]}>
            {mode === 'register' ? t('login.invitationRegister') : t('login.invitationSignIn')}
          </Text>
        </View>
      ) : null}
      {mode === 'register' && (
        <Field label={t('login.name')} value={name} onChangeText={setName} autoCapitalize="words" placeholder={t('login.namePlaceholder')} returnKeyType="next" submitBehavior="submit" onSubmitEditing={() => emailRef.current?.focus()} />
      )}
      <Field label={t('login.email')} value={email} onChangeText={setEmail} autoCapitalize="none" keyboardType="email-address" placeholder={t('login.emailPlaceholder')} ref={emailRef} returnKeyType="next" submitBehavior="submit" onSubmitEditing={() => passwordRef.current?.focus()} />
      {/* The forgot link sits closer to the password than the form gap. */}
      <View style={styles.passwordGroup}>
        <PasswordField
          label={t('login.password')}
          value={password}
          onChangeText={setPassword}
          ref={passwordRef}
          autoComplete={mode === 'register' ? 'new-password' : 'current-password'}
          returnKeyType="go"
          onSubmitEditing={submit}
        />
        {/* A17: say the rule before it fails, not only when resetting it. */}
        {mode === 'register' && (
          <Text style={[styles.hint, { color: c.inkMuted }]}>
            {t('login.passwordHint', { min: MIN_PASSWORD_LENGTH })}
          </Text>
        )}
        {mode === 'login' && (
          <View style={styles.forgot}>
            <TextButton label={t('password.forgotLink')} onPress={openForgotPassword} />
          </View>
        )}
      </View>

      {mode === 'register' && (
        <View style={styles.consent}>
          <Checkbox label={t('login.consent')} checked={consent} onPress={() => { setConsent(!consent); setError(null); }} />
          <LegalLinks />
        </View>
      )}

      {error && <InlineNotice tone="danger" message={error} />}

      <Button label={mode === 'login' ? t('login.signIn') : t('login.signUp')} onPress={submit} loading={loading} disabled={mode === 'register' && !consent} fullWidth />

      <TextButton
        label={mode === 'login' ? t('login.switchToRegister') : t('login.switchToLogin')}
        onPress={() => { setMode(mode === 'login' ? 'register' : 'login'); setError(null); }}
      />

      <Text style={[styles.notice, { color: c.inkMuted }]}>{t('login.medicalNotice')}</Text>
    </AuthShell>
  );
}

const styles = StyleSheet.create({
  passwordGroup: { gap: Spacing.one },
  forgot: { alignItems: 'flex-end' },
  notice: { ...Type.secondary, textAlign: 'center' },
  hint: Type.secondary,
  consent: { gap: Spacing.one },
  invitation: { borderRadius: Radius.md, padding: Spacing.three, gap: Spacing.one },
  invitationCode: Type.secondaryStrong,
  invitationText: Type.secondary,
});
