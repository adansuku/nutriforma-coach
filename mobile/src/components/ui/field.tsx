import { StyleSheet, Text, TextInput, View, type TextInputProps } from 'react-native';
import { useColors } from '@/hooks/use-colors';

type Props = TextInputProps & { label: string };

// Labelled text input with the inset "write here" look.
export function Field({ label, ...inputProps }: Props) {
  const c = useColors();
  return (
    <View style={styles.wrap}>
      <Text style={[styles.label, { color: c.text }]}>{label}</Text>
      <TextInput
        accessibilityLabel={label}
        placeholderTextColor={c.textSecondary}
        style={[styles.input, { backgroundColor: c.backgroundElement, color: c.text }]}
        {...inputProps}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: 6 },
  label: { fontSize: 13, fontWeight: '600' },
  input: { height: 50, borderRadius: 12, paddingHorizontal: 16, fontSize: 15 },
});
