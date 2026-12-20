import { Ionicons } from '@expo/vector-icons';
import { Pressable, StyleSheet, Text } from 'react-native';
import { Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = {
  label: string;
  checked: boolean;
  onPress: () => void;
  disabled?: boolean;
};

// Labelled checkbox (consent, medical disclaimer). The whole row is the 48 px
// target. Checked uses `greenText` (5:1 on white), not `green` (2.4:1), so the
// state is visible to everyone (audit: 3:1 for UI marks).
export function Checkbox({ label, checked, onPress, disabled }: Props) {
  const c = useColors();

  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      accessibilityRole="checkbox"
      accessibilityLabel={label}
      accessibilityState={{ checked, disabled: Boolean(disabled) }}
      style={({ pressed }) => [styles.row, (pressed || disabled) && styles.dimmed]}
    >
      <Ionicons name={checked ? 'checkbox' : 'square-outline'} size={26} color={checked ? c.greenText : c.inkMuted} />
      <Text style={[styles.label, { color: c.ink }]}>{label}</Text>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two, minHeight: TouchTarget },
  label: { ...Type.body, flex: 1 },
  dimmed: { opacity: 0.7 },
});
