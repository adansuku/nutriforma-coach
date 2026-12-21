import { Ionicons } from '@expo/vector-icons';
import { Pressable, StyleSheet, Text } from 'react-native';
import { Pressed, Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { useFocusRing } from './focus-ring';

type Props = {
  label: string;
  /** Chosen: a tick and a `greenText` border, not only the fill colour (A10). */
  selected: boolean;
  /** `radio` inside an OptionGroup, `checkbox` inside a MultiOptionGroup. */
  role: 'radio' | 'checkbox';
  onPress: () => void;
  /** Sits on a surface card: an idle chip takes the background token. */
  onSurface?: boolean;
};

// One choice of OptionGroup / MultiOptionGroup: a 48 px pill. The chosen one
// is told apart by shape as well as colour (tick + 2 px border, the border is
// transparent otherwise so nothing shifts), it dims while pressed and shows a
// focus ring on web.
export function OptionChip({ label, selected, role, onPress, onSurface }: Props) {
  const c = useColors();
  const focus = useFocusRing();

  return (
    <Pressable
      onPress={onPress}
      accessibilityRole={role}
      accessibilityLabel={label}
      accessibilityState={role === 'radio' ? { selected, checked: selected } : { checked: selected }}
      aria-checked={selected}
      onFocus={focus.onFocus}
      onBlur={focus.onBlur}
      style={({ pressed }) => [
        styles.chip,
        {
          backgroundColor: selected ? c.greenSoftStrong : onSurface ? c.background : c.surface,
          borderColor: selected ? c.greenText : 'transparent',
        },
        pressed && styles.pressed,
        focus.ring,
      ]}
    >
      {selected ? <Ionicons testID="option-check" name="checkmark" size={18} color={c.greenText} /> : null}
      <Text style={[styles.text, { color: selected ? c.greenText : c.ink }]}>{label}</Text>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  chip: {
    minHeight: TouchTarget,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: Spacing.one,
    paddingHorizontal: Spacing.three,
    paddingVertical: Spacing.two,
    borderRadius: Radius.pill,
    borderWidth: 2,
  },
  text: { ...Type.secondaryStrong, flexShrink: 1 },
  pressed: Pressed,
});
