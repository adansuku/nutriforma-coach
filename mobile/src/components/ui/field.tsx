import { StyleSheet, Text, TextInput, View, type TextInputProps } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = TextInputProps & { label: string };

// Labelled text input on the surface token.
export function Field({ label, ...inputProps }: Props) {
  const c = useColors();
  return (
    <View style={styles.wrap}>
      <Text style={[styles.label, { color: c.ink }]}>{label}</Text>
      <TextInput
        accessibilityLabel={label}
        placeholderTextColor={c.inkMuted}
        style={[styles.input, { backgroundColor: c.surface, color: c.ink }]}
        {...inputProps}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: Spacing.one },
  label: Type.secondaryStrong,
  input: { minHeight: 56, borderRadius: Radius.md, paddingHorizontal: Spacing.three, ...Type.body },
});
