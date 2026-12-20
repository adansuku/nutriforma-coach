import { Ionicons } from '@expo/vector-icons';
import { type Href } from 'expo-router';
import { useContext } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { SafeAreaInsetsContext } from 'react-native-safe-area-context';
import { Spacing, TouchTarget, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useGoBack } from '@/hooks/use-go-back';

type Props = {
  title: string;
  onBack?: () => void;
  /** Where back leads when there is no history (web reload, deep link). */
  fallback?: Href;
  right?: React.ReactNode;
  /** Root tabs (Hoy, Check-in, Progreso, Perfil) have no back arrow. */
  showBack?: boolean;
};

// Common screen header (NUTRI-111). It owns the top safe area and its own side
// margin, so it goes OUTSIDE the ScrollView, as the first child of the screen:
// the title then sits at the same height on every screen and does not scroll
// away. Without a SafeAreaProvider (unit tests) the inset is 0.
export function ScreenHeader({ title, onBack, fallback, right, showBack = true }: Props) {
  const c = useColors();
  const insets = useContext(SafeAreaInsetsContext);
  const defaultBack = useGoBack(fallback);
  const goBack = onBack ?? defaultBack;

  return (
    <View style={[styles.wrap, { backgroundColor: c.background, paddingTop: (insets?.top ?? 0) + Spacing.two }]}>
      {showBack ? (
        <Pressable
          onPress={goBack}
          accessibilityRole="button"
          accessibilityLabel={t('common.back')}
          hitSlop={8}
          style={({ pressed }) => [styles.back, pressed && styles.dimmed]}
        >
          <Ionicons name="chevron-back" size={24} color={c.ink} />
        </Pressable>
      ) : null}
      <Text style={[styles.title, { color: c.ink }]} numberOfLines={1} accessibilityRole="header">
        {title}
      </Text>
      <View style={styles.right}>{right}</View>
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    minHeight: TouchTarget,
    paddingBottom: Spacing.two,
    paddingHorizontal: Spacing.three,
  },
  back: {
    width: TouchTarget,
    height: TouchTarget,
    alignItems: 'center',
    justifyContent: 'center',
    marginLeft: -Spacing.two,
  },
  title: { ...Type.title, flex: 1 },
  right: { minWidth: TouchTarget, minHeight: TouchTarget, alignItems: 'flex-end', justifyContent: 'center' },
  dimmed: { opacity: 0.7 },
});
