import { ActivityIndicator, Pressable, StyleSheet, Text } from 'react-native';
import { ButtonHeight, Radius, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = {
  label: string;
  onPress: () => void;
  /** Accessible name when the visible label repeats on screen; start it with `label`. */
  accessibilityLabel?: string;
  variant?: 'primary' | 'secondary' | 'tertiary' | 'danger';
  loading?: boolean;
  disabled?: boolean;
  fullWidth?: boolean;
  /** Extra context for screen readers when the label alone is not enough. */
  accessibilityHint?: string;
};

// Single action button: green primary, ink secondary, surface tertiary.
// Pill shaped and 56 px tall so it stays comfortable for every age.
export function Button({
  label,
  onPress,
  variant = 'primary',
  loading,
  disabled,
  accessibilityLabel,
  fullWidth,
  accessibilityHint,
}: Props) {
  const c = useColors();
  const palette = {
    primary: { background: c.green, text: c.onGreen },
    secondary: { background: c.ink, text: c.background },
    tertiary: { background: c.surface, text: c.ink },
    danger: { background: c.danger, text: c.background },
  }[variant];

  return (
    <Pressable
      onPress={onPress}
      disabled={disabled || loading}
      accessibilityRole="button"
      accessibilityLabel={accessibilityLabel ?? label}
      accessibilityHint={accessibilityHint}
      accessibilityState={{ disabled: Boolean(disabled || loading), busy: Boolean(loading) }}
      style={({ pressed }) => [
        styles.base,
        { backgroundColor: palette.background },
        fullWidth && styles.fullWidth,
        (pressed || disabled) && styles.dimmed,
      ]}
    >
      {loading ? (
        <ActivityIndicator color={palette.text} />
      ) : (
        <Text style={[styles.label, { color: palette.text }]}>{label}</Text>
      )}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  base: {
    height: ButtonHeight,
    borderRadius: Radius.pill,
    alignItems: 'center',
    justifyContent: 'center',
    paddingHorizontal: 24,
  },
  fullWidth: { alignSelf: 'stretch' },
  label: Type.bodyStrong,
  dimmed: { opacity: 0.75 },
});
