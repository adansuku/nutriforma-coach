import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import type { Option } from '@/constants/profile-options';

type Props = {
  label: string;
  options: Option[];
  values: string[];
  onChange: (values: string[]) => void;
  /** Hide the label when the screen already renders the question. */
  hideLabel?: boolean;
  /** Sits on a surface card: idle chips take the background token. */
  onSurface?: boolean;
};

// Multi-choice chips (same look as OptionGroup). Each chip toggles its value;
// the order of `values` follows `options`, so payloads stay stable.
export function MultiOptionGroup({ label, options, values, onChange, hideLabel, onSurface }: Props) {
  const c = useColors();

  const toggle = (value: string) => {
    const next = values.includes(value) ? values.filter((v) => v !== value) : [...values, value];
    onChange(options.map((opt) => opt.value).filter((v) => next.includes(v)));
  };

  return (
    <View style={styles.wrap}>
      {!hideLabel && <Text style={[styles.label, { color: c.ink }]}>{label}</Text>}
      <View style={styles.chips} accessibilityLabel={label}>
        {options.map((opt) => {
          const checked = values.includes(opt.value);
          return (
            <Pressable
              key={opt.value}
              onPress={() => toggle(opt.value)}
              accessibilityRole="checkbox"
              accessibilityLabel={opt.label}
              accessibilityState={{ checked }}
              aria-checked={checked}
              style={[
                styles.chip,
                { backgroundColor: checked ? c.greenSoftStrong : onSurface ? c.background : c.surface },
              ]}
            >
              <Text style={[styles.chipText, { color: checked ? c.greenText : c.ink }]}>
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
