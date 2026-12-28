import { StyleSheet, Text, View } from 'react-native';
import { Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import type { Option } from '@/constants/profile-options';
import { OptionChip } from './option-chip';

type Props = {
  label: string;
  options: Option[];
  value: string | null;
  onChange: (value: string) => void;
  /** Hide the label when the screen already renders the question. */
  hideLabel?: boolean;
  /** Sits on a surface card: idle chips take the background token. */
  onSurface?: boolean;
};

// Single-choice chips. Used for the profile enums in the onboarding wizard.
export function OptionGroup({ label, options, value, onChange, hideLabel, onSurface }: Props) {
  const c = useColors();
  return (
    <View style={styles.wrap}>
      {!hideLabel && <Text style={[styles.label, { color: c.ink }]}>{label}</Text>}
      <View style={styles.chips} accessibilityRole="radiogroup" accessibilityLabel={label}>
        {options.map((opt) => (
          <OptionChip
            key={opt.value}
            label={opt.label}
            role="radio"
            selected={opt.value === value}
            onPress={() => onChange(opt.value)}
            onSurface={onSurface}
          />
        ))}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: Spacing.two },
  label: Type.secondaryStrong,
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.two },
});
