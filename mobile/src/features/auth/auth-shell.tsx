import { Ionicons } from '@expo/vector-icons';
import { type Href } from 'expo-router';
import { useContext } from 'react';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaInsetsContext } from 'react-native-safe-area-context';
import { Reveal } from '@/components/ui/reveal';
import { Brand, Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { useGoBack } from '@/hooks/use-go-back';
import { t } from '@/i18n';

type ShellProps = {
  /** What this screen is for, under the brand name. */
  subtitle: string;
  /** Shows a «back» arrow; where it leads when there is no history. */
  backFallback?: Href;
  children: React.ReactNode;
};

// Brand header and centred form column shared by the signed-out screens
// (login, forgot-password, reset-password).
export function AuthShell({ subtitle, backFallback, children }: ShellProps) {
  const c = useColors();

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: c.background }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      {backFallback ? <AuthBack fallback={backFallback} /> : null}
      <ScrollView contentContainerStyle={styles.container} keyboardShouldPersistTaps="handled">
        <View style={styles.brand}>
          <View style={styles.mark}><Text style={styles.markText}>N</Text></View>
          <Text style={[styles.title, { color: c.ink }]}>Nutriforma</Text>
          <Text accessibilityRole="header" style={[styles.subtitle, { color: c.inkMuted }]}>{subtitle}</Text>
        </View>

        <View style={styles.form}>{children}</View>
      </ScrollView>
    </KeyboardAvoidingView>
  );
}

// Visible way back (A15): without it iOS only has the edge gesture. Same
// arrow as ScreenHeader, below the status bar, with no title (the brand
// block already names the screen).
function AuthBack({ fallback }: { fallback: Href }) {
  const c = useColors();
  const insets = useContext(SafeAreaInsetsContext);
  const goBack = useGoBack(fallback);

  return (
    <View style={[styles.backBar, { paddingTop: (insets?.top ?? 0) + Spacing.two }]}>
      <Pressable
        onPress={goBack}
        accessibilityRole="button"
        accessibilityLabel={t('common.back')}
        hitSlop={8}
        style={({ pressed }) => [styles.back, pressed && styles.dimmed]}
      >
        <Ionicons name="chevron-back" size={24} color={c.ink} />
      </Pressable>
    </View>
  );
}

// Error of the whole form (rejected request, no connection).
export function AuthError({ children }: { children: string }) {
  const c = useColors();
  return (
    <Text accessibilityRole="alert" accessibilityLiveRegion="polite" style={[styles.error, { color: c.danger }]}>
      {children}
    </Text>
  );
}

type NoticeProps = {
  title: string;
  body: string;
  tone?: 'success' | 'neutral';
};

// Outcome that takes the place of a form; announced when it appears.
export function AuthNotice({ title, body, tone = 'success' }: NoticeProps) {
  const c = useColors();
  const palette = {
    success: { background: c.greenSoft, text: c.greenText },
    neutral: { background: c.surface, text: c.ink },
  }[tone];

  return (
    <Reveal style={[styles.notice, { backgroundColor: palette.background }]}>
      <View accessibilityRole="alert" accessibilityLiveRegion="polite" style={styles.noticeText}>
        <Text style={[styles.noticeTitle, { color: palette.text }]}>{title}</Text>
        <Text style={[styles.noticeBody, { color: palette.text }]}>{body}</Text>
      </View>
    </Reveal>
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
  error: Type.secondaryStrong,
  notice: { borderRadius: Radius.md, padding: 16 },
  noticeText: { gap: 4 },
  noticeTitle: Type.bodyStrong,
  noticeBody: Type.secondary,
  backBar: { paddingHorizontal: Spacing.three, paddingBottom: Spacing.two },
  back: { width: TouchTarget, height: TouchTarget, alignItems: 'center', justifyContent: 'center', marginLeft: -Spacing.two },
  dimmed: { opacity: 0.7 },
});
