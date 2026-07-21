import { useRouter } from 'expo-router';
import { useState } from 'react';
import { KeyboardAvoidingView, Platform, ScrollView, StyleSheet, Text, View } from 'react-native';
import { ApiError } from '@/api/client';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { Brand } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

export default function Login() {
  const router = useRouter();
  const { signIn, signUp } = useAuth();
  const c = useColors();

  const [mode, setMode] = useState<'login' | 'register'>('login');
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  const submit = async () => {
    setError(null);
    setLoading(true);
    try {
      if (mode === 'register') {
        await signUp(email.trim(), password, name.trim());
      } else {
        await signIn(email.trim(), password);
      }
      // Let the entry gate decide: onboarding (no profile) or the app.
      router.replace('/');
    } catch (e) {
      setError(e instanceof ApiError ? e.message : 'No se pudo conectar');
    } finally {
      setLoading(false);
    }
  };

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: c.background }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScrollView contentContainerStyle={styles.container} keyboardShouldPersistTaps="handled">
        <View style={styles.brand}>
          <View style={styles.mark}><Text style={styles.markText}>N</Text></View>
          <Text style={[styles.title, { color: c.text }]}>Nutriforma</Text>
          <Text style={[styles.subtitle, { color: c.textSecondary }]}>
            {mode === 'login' ? 'Bienvenido de vuelta' : 'Crea tu cuenta'}
          </Text>
        </View>

        <View style={styles.form}>
          {mode === 'register' && (
            <Field label="Nombre" value={name} onChangeText={setName} autoCapitalize="words" placeholder="Tu nombre" />
          )}
          <Field label="Email" value={email} onChangeText={setEmail} autoCapitalize="none" keyboardType="email-address" placeholder="tu@email.com" />
          <Field label="Contraseña" value={password} onChangeText={setPassword} secureTextEntry placeholder="••••••••" />

          {error && <Text style={styles.error}>{error}</Text>}

          <Button label={mode === 'login' ? 'Entrar' : 'Crear cuenta'} onPress={submit} loading={loading} />

          <Text
            style={[styles.switch, { color: Brand.greenDeep }]}
            onPress={() => { setMode(mode === 'login' ? 'register' : 'login'); setError(null); }}
          >
            {mode === 'login' ? '¿No tienes cuenta? Regístrate' : '¿Ya tienes cuenta? Entra'}
          </Text>
        </View>
      </ScrollView>
    </KeyboardAvoidingView>
  );
}

const styles = StyleSheet.create({
  container: { flexGrow: 1, justifyContent: 'center', padding: 28, gap: 32, maxWidth: 460, width: '100%', alignSelf: 'center' },
  brand: { alignItems: 'center', gap: 10 },
  mark: { width: 56, height: 56, borderRadius: 18, backgroundColor: Brand.green, alignItems: 'center', justifyContent: 'center' },
  markText: { color: '#08130c', fontSize: 28, fontWeight: '800' },
  title: { fontSize: 30, fontWeight: '800', letterSpacing: -0.5 },
  subtitle: { fontSize: 15, fontWeight: '500' },
  form: { gap: 16 },
  error: { color: '#d14343', fontSize: 14, fontWeight: '600' },
  switch: { textAlign: 'center', fontSize: 14, fontWeight: '600', marginTop: 4 },
});
