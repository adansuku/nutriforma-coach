import { StyleSheet, Text, TextInput, View, type TextInputProps } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = TextInputProps & {
  label: string;
  ref?: React.Ref<TextInput>;
  /** Why the value is not accepted; shown under the input and announced. */
  error?: string | null;
  /** The field sits on a surface card: the input takes the background token. */
  onSurface?: boolean;
};

// Labelled text input on the surface token.
export function Field({ label, ref, error, onSurface, ...inputProps }: Props) {
  const c = useColors();
  return (
    <View style={styles.wrap}>
      <Text style={[styles.label, { color: c.ink }]}>{label}</Text>
      <TextInput
        ref={ref}
        accessibilityLabel={label}
        accessibilityHint={error ?? undefined}
        placeholderTextColor={c.inkMuted}
        style={[
          styles.input,
          { backgroundColor: onSurface ? c.background : c.surface, color: c.ink },
          inputProps.multiline && styles.multiline,
          Boolean(error) && { borderColor: c.danger },
        ]}
        {...inputProps}
      />
      {error ? (
        <Text role="alert" accessibilityLiveRegion="polite" style={[styles.error, { color: c.danger }]}>
          {error}
        </Text>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: Spacing.one },
  label: Type.secondaryStrong,
  input: { minHeight: 56, borderRadius: Radius.md, paddingHorizontal: Spacing.three, borderWidth: 1, borderColor: 'transparent', ...Type.body },
  multiline: { minHeight: 96, paddingVertical: Spacing.three, textAlignVertical: 'top' },
  error: Type.secondaryStrong,
});
