import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = {
  label: string;
  selected?: boolean;
  onPress?: () => void;
  tone?: 'neutral' | 'draft';
  disabled?: boolean;
};

// Small rounded label. `selected` uses the greenSoft selection background; the
// `draft` tone flags AI content pending review.
export function Chip({ label, selected, onPress, tone = 'neutral', disabled }: Props) {
  const c = useColors();
  const tones = {
    neutral: {
      background: selected ? c.greenSoftStrong : c.surface,
      text: selected ? c.greenText : c.ink,
    },
    draft: { background: c.draftChip, text: c.draftText },
  }[tone];
  const chipStyle = [styles.chip, { backgroundColor: tones.background }, disabled && styles.dimmed];
  const text = <Text style={[styles.label, { color: tones.text }]}>{label}</Text>;

  if (!onPress) {
    return <View style={chipStyle}>{text}</View>;
  }

  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      accessibilityRole="button"
      accessibilityLabel={label}
      accessibilityState={{ selected: Boolean(selected), disabled: Boolean(disabled) }}
      style={({ pressed }) => [...chipStyle, pressed && styles.dimmed]}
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
  label: Type.label,
  dimmed: { opacity: 0.6 },
});
