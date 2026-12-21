import { Ionicons } from '@expo/vector-icons';
import { type Href } from 'expo-router';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { BrandMark } from '@/components/ui/brand-mark';
import { AuthMaxWidth, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { useGoBack } from '@/hooks/use-go-back';
import { useTopInset } from '@/hooks/use-top-inset';
import { t } from '@/i18n';

type ShellProps = {
  /** What this screen is for, under the brand name; it is the screen header. */
  subtitle: string;
  /** Shows a «back» arrow; where it leads when there is no history. */
  backFallback?: Href;
  children: React.ReactNode;
};

// Brand header and centred form column shared by the access screens (login,
// forgot/reset password, invitation, not found). The one place that sets
// their measure (`AuthMaxWidth`), side margin and brand mark (audit A12, A16).
export function AuthShell({ subtitle, backFallback, children }: ShellProps) {
  const c = useColors();
  const topInset = useTopInset();

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: c.background }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      {backFallback ? <AuthBack fallback={backFallback} /> : null}
      <ScrollView
        contentContainerStyle={[styles.container, !backFallback && { paddingTop: topInset + Spacing.five }]}
        keyboardShouldPersistTaps="handled"
      >
        <View style={styles.brand}>
          <BrandMark />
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
  const topInset = useTopInset();
  const goBack = useGoBack(fallback);

  return (
    <View style={[styles.backBar, { paddingTop: topInset + Spacing.two }]}>
      <Pressable
        onPress={goBack}
        accessibilityRole="button"
        accessibilityLabel={t('common.back')}
        hitSlop={Spacing.two}
        style={({ pressed }) => [styles.back, pressed && styles.dimmed]}
      >
        <Ionicons name="chevron-back" size={24} color={c.ink} />
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flexGrow: 1,
    justifyContent: 'center',
    paddingHorizontal: Spacing.screen,
    paddingVertical: Spacing.five,
    gap: Spacing.five,
    maxWidth: AuthMaxWidth,
    width: '100%',
    alignSelf: 'center',
  },
  brand: { alignItems: 'center', gap: Spacing.two },
  title: Type.title,
  subtitle: { ...Type.secondary, textAlign: 'center' },
  form: { gap: Spacing.three },
  backBar: { paddingHorizontal: Spacing.screen, paddingBottom: Spacing.two },
  back: { width: TouchTarget, height: TouchTarget, alignItems: 'center', justifyContent: 'center', marginLeft: -Spacing.two },
  dimmed: { opacity: 0.7 },
});
