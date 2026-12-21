import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Disabled, Pressed, Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { useFocusRing } from './focus-ring';

type Props = {
  label: string;
  selected?: boolean;
  onPress?: () => void;
  tone?: 'neutral' | 'draft';
  disabled?: boolean;
};

// Small rounded label. `selected` uses the greenSoft selection background; the
// `draft` tone flags AI content pending review. A pressable chip is a real
// target: at least 48 px tall (C3, C15, T4), with the shared pressed and
// disabled feedback and a keyboard focus ring on web. A static chip (no
// `onPress`) stays a compact label.
export function Chip({ label, selected, onPress, tone = 'neutral', disabled }: Props) {
  const c = useColors();
  const focus = useFocusRing();
  const tones = {
    neutral: {
      background: selected ? c.greenSoftStrong : c.surface,
      text: selected ? c.greenText : c.ink,
    },
    draft: { background: c.draftChip, text: c.draftText },
  }[tone];
  const text = <Text style={[styles.label, { color: tones.text }]}>{label}</Text>;

  if (!onPress) {
    return <View style={[styles.chip, { backgroundColor: tones.background }, disabled && styles.disabled]}>{text}</View>;
  }

  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      accessibilityRole="button"
      accessibilityLabel={label}
      accessibilityState={{ selected: Boolean(selected), disabled: Boolean(disabled) }}
      onFocus={focus.onFocus}
      onBlur={focus.onBlur}
      style={({ pressed }) => [
        styles.chip,
        styles.target,
        { backgroundColor: tones.background },
        disabled ? styles.disabled : pressed && styles.pressed,
        focus.ring,
      ]}
    >
      {text}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  chip: {
    alignSelf: 'flex-start',
    paddingHorizontal: Spacing.three,
    paddingVertical: Spacing.two,
    borderRadius: Radius.pill,
  },
  target: { minHeight: TouchTarget, minWidth: TouchTarget, alignItems: 'center', justifyContent: 'center' },
  label: Type.label,
  pressed: Pressed,
  disabled: Disabled,
});
