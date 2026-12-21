import { Pressable, StyleSheet, Text } from 'react-native';
import { TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = {
  label: string;
  onPress: () => void;
  /** Accessible name when the visible label repeats on screen; start it with `label`. */
  accessibilityLabel?: string;
  tone?: 'green' | 'danger' | 'muted';
  disabled?: boolean;
  /**
   * `start` lines the label up with the text of a column (labels, fields)
   * instead of centring it in the column's width (A11).
   */
  align?: 'center' | 'start';
};

// Low-emphasis action rendered as text (secondary choices, destructive
// entry points). Keeps the documented minimum touch target.
export function TextButton({ label, onPress, tone = 'green', disabled, accessibilityLabel, align = 'center' }: Props) {
  const c = useColors();
  const color = { green: c.greenText, danger: c.danger, muted: c.inkMuted }[tone];

  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      accessibilityRole="button"
      accessibilityLabel={accessibilityLabel ?? label}
      accessibilityState={{ disabled: Boolean(disabled) }}
      hitSlop={4}
      style={({ pressed }) => [styles.base, align === 'start' && styles.start, (pressed || disabled) && styles.dimmed]}
    >
      <Text style={[styles.label, { color }]}>{label}</Text>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  base: { minHeight: TouchTarget, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 12 },
  start: { alignSelf: 'flex-start', alignItems: 'flex-start', paddingHorizontal: 0 },
  label: Type.secondaryStrong,
  dimmed: { opacity: 0.6 },
});
