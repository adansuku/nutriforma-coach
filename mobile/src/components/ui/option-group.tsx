import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import type { Option } from '@/constants/profile-options';

type Props = {
  label: string;
  options: Option[];
  value: string | null;
  onChange: (value: string) => void;
  /** Hide the label when the screen already renders the question. */
  hideLabel?: boolean;
};

// Single-choice chips. Used for the profile enums in the onboarding wizard.
export function OptionGroup({ label, options, value, onChange, hideLabel }: Props) {
  const c = useColors();
  return (
    <View style={styles.wrap}>
      {!hideLabel && <Text style={[styles.label, { color: c.ink }]}>{label}</Text>}
      <View style={styles.chips} accessibilityRole="radiogroup">
        {options.map((opt) => {
          const selected = opt.value === value;
          return (
            <Pressable
              key={opt.value}
              onPress={() => onChange(opt.value)}
              accessibilityRole="radio"
              accessibilityLabel={opt.label}
              accessibilityState={{ selected }}
              style={[
                styles.chip,
                { backgroundColor: selected ? c.greenSoftStrong : c.surface },
              ]}
            >
              <Text style={[styles.chipText, { color: selected ? c.greenText : c.ink }]}>
                {opt.label}
              </Text>
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: Spacing.two },
  label: Type.secondaryStrong,
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.two },
  chip: {
    minHeight: 48,
    justifyContent: 'center',
    paddingHorizontal: Spacing.three,
    paddingVertical: Spacing.two,
    borderRadius: Radius.pill,
  },
  chipText: Type.secondaryStrong,
});
