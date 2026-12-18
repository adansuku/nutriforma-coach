import { useLocalSearchParams, useRouter } from 'expo-router';
import { useRef, useState } from 'react';
import { KeyboardAvoidingView, Platform, ScrollView, StyleSheet, Text, TextInput, View } from 'react-native';
import { ApiError } from '@/api/client';
import { useAuth } from '@/auth/context';
import { Check } from '@/features/legal/disclaimer-gate';
import { LegalLinks } from '@/features/legal/legal-links';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { Brand, Radius, Type } from '@/constants/theme';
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
      setError(e instanceof ApiError ? e.message : t('login.connectionError'));
    } finally {
      inFlight.current = false;
      setLoading(false);
    }
  };

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: c.background }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScrollView contentContainerStyle={styles.container} keyboardShouldPersistTaps="handled">
        <View style={styles.brand}>
          <View style={styles.mark}><Text style={styles.markText}>N</Text></View>
          <Text style={[styles.title, { color: c.ink }]}>Nutriforma</Text>
          <Text style={[styles.subtitle, { color: c.inkMuted }]}>
            {mode === 'login' ? t('login.welcomeBack') : t('login.createAccount')}
          </Text>
        </View>

        <View style={styles.form}>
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
          <Field label={t('login.password')} value={password} onChangeText={setPassword} secureTextEntry ref={passwordRef} returnKeyType="go" onSubmitEditing={submit} />

          {mode === 'register' && (
            <View style={styles.consent}>
              <Check label={t('login.consent')} checked={consent} onPress={() => { setConsent(!consent); setError(null); }} />
              <LegalLinks />
            </View>
          )}

          {error && <Text style={styles.error}>{error}</Text>}

          <Button label={mode === 'login' ? t('login.signIn') : t('login.signUp')} onPress={submit} loading={loading} disabled={mode === 'register' && !consent} fullWidth />

          <Text
            style={[styles.switch, { color: Brand.greenText }]}
            onPress={() => { setMode(mode === 'login' ? 'register' : 'login'); setError(null); }}
          >
            {mode === 'login' ? t('login.switchToRegister') : t('login.switchToLogin')}
          </Text>

          <Text style={[styles.notice, { color: c.inkMuted }]}>{t('login.medicalNotice')}</Text>
        </View>
      </ScrollView>
    </KeyboardAvoidingView>
  );
}

const styles = StyleSheet.create({
  container: { flexGrow: 1, justifyContent: 'center', padding: 28, gap: 32, maxWidth: 460, width: '100%', alignSelf: 'center' },
  brand: { alignItems: 'center', gap: 10 },
  mark: { width: 56, height: 56, borderRadius: Radius.lg, backgroundColor: Brand.green, alignItems: 'center', justifyContent: 'center' },
  markText: { ...Type.subtitle, color: Brand.onGreen },
  title: Type.title,
  subtitle: Type.secondary,
  form: { gap: 16 },
  error: { ...Type.secondaryStrong, color: Brand.danger },
  switch: { ...Type.secondaryStrong, textAlign: 'center', marginTop: 4 },
  notice: { ...Type.secondary, textAlign: 'center', marginTop: 12 },
  consent: { gap: 4 },
  invitation: { borderRadius: Radius.md, padding: 14, gap: 2 },
  invitationCode: Type.secondaryStrong,
  invitationText: Type.secondary,
});
