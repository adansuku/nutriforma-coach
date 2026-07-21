import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Brand } from '@/constants/theme';
import type { Option } from '@/constants/profile-options';
import { useColors } from '@/hooks/use-colors';

type Props = {
  label: string;
  options: Option[];
  value: string | null;
  onChange: (value: string) => void;
};

// Single-choice chips. Used for the profile enums in the onboarding wizard.
export function OptionGroup({ label, options, value, onChange }: Props) {
  const c = useColors();
  return (
    <View style={styles.wrap}>
      <Text style={[styles.label, { color: c.text }]}>{label}</Text>
      <View style={styles.chips}>
        {options.map((opt) => {
          const selected = opt.value === value;
          return (
            <Pressable
              key={opt.value}
              onPress={() => onChange(opt.value)}
              style={[
                styles.chip,
                { backgroundColor: selected ? Brand.green : c.backgroundElement },
              ]}
            >
              <Text style={[styles.chipText, { color: selected ? '#08130c' : c.text }]}>{opt.label}</Text>
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: 10 },
  label: { fontSize: 15, fontWeight: '700' },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  chip: { paddingHorizontal: 16, paddingVertical: 10, borderRadius: 999 },
  chipText: { fontSize: 14, fontWeight: '600' },
});
