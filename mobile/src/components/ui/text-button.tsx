import { Pressable, StyleSheet, Text } from 'react-native';
import { Disabled, Pressed, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { useFocusRing } from './focus-ring';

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
// entry points). Its own box is at least 48×48 (T4), so a short word is still
// easy to hit; `danger` uses the AA danger text (readable on surface too).
export function TextButton({ label, onPress, tone = 'green', disabled, accessibilityLabel, align = 'center' }: Props) {
  const c = useColors();
  const focus = useFocusRing();
  const color = { green: c.greenText, danger: c.dangerText, muted: c.inkMuted }[tone];

  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      accessibilityRole="button"
      accessibilityLabel={accessibilityLabel ?? label}
      accessibilityState={{ disabled: Boolean(disabled) }}
      onFocus={focus.onFocus}
      onBlur={focus.onBlur}
      style={({ pressed }) => [
        styles.base,
        align === 'start' && styles.start,
        disabled ? styles.disabled : pressed && styles.pressed,
        focus.ring,
      ]}
    >
      <Text style={[styles.label, { color }]}>{label}</Text>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  base: {
    minHeight: TouchTarget,
    minWidth: TouchTarget,
    alignItems: 'center',
    justifyContent: 'center',
    paddingHorizontal: 12,
  },
  start: { alignSelf: 'flex-start', alignItems: 'flex-start', paddingHorizontal: 0 },
  label: Type.secondaryStrong,
  pressed: Pressed,
  disabled: Disabled,
});
