import { useState } from 'react';
import { Platform, StyleSheet, Text, TextInput, View, type TextInputProps } from 'react-native';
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

// Labelled text input on the surface token. Focus draws its own `greenText`
// border (5:1, visible to everyone) instead of the browser's blue outline, and
// an error keeps the `danger` border while focused (audit A25).
export function Field({ label, ref, error, onSurface, onFocus, onBlur, ...inputProps }: Props) {
  const c = useColors();
  const [focused, setFocused] = useState(false);
  const borderColor = error ? c.danger : focused ? c.greenText : 'transparent';
  return (
    <View style={styles.wrap}>
      <Text style={[styles.label, { color: c.ink }]}>{label}</Text>
      <TextInput
        ref={ref}
        accessibilityLabel={label}
        accessibilityHint={error ?? undefined}
        placeholderTextColor={c.inkMuted}
        onFocus={(event) => {
          setFocused(true);
          onFocus?.(event);
        }}
        onBlur={(event) => {
          setFocused(false);
          onBlur?.(event);
        }}
        style={[
          styles.input,
          { backgroundColor: onSurface ? c.background : c.surface, color: c.ink, borderColor },
          inputProps.multiline && styles.multiline,
          Platform.OS === 'web' && styles.noOutline,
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
  input: { minHeight: 56, borderRadius: Radius.md, paddingHorizontal: Spacing.three, borderWidth: 2, ...Type.body },
  noOutline: { outlineWidth: 0 },
  multiline: { minHeight: 96, paddingVertical: Spacing.three, textAlignVertical: 'top' },
  error: Type.secondaryStrong,
});
