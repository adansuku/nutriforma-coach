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
  /** Tertiary only: the button sits on a surface card, so it takes the background fill. */
  onSurface?: boolean;
};

// Single action button, pill shaped and 56 px tall for every age:
// - primary: green + onGreen, the one main action of a screen;
// - secondary: ink + background;
// - tertiary: surface + ink (background + ink with `onSurface`), cancel / minor;
// - danger: danger + white text (4.6:1, AA) — ONLY to confirm a destructive
//   action, inside ConfirmBlock; the entry point to it is a SettingRow
//   `danger` or a TextButton `danger`, never a red button on its own.
export function Button({
  label,
  onPress,
  variant = 'primary',
  loading,
  disabled,
  accessibilityLabel,
  fullWidth,
  accessibilityHint,
  onSurface,
}: Props) {
  const c = useColors();
  const palette = {
    primary: { background: c.green, text: c.onGreen },
    secondary: { background: c.ink, text: c.background },
    tertiary: { background: onSurface ? c.background : c.surface, text: c.ink },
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
