import { ActivityIndicator, Pressable, StyleSheet, Text } from 'react-native';
import { Brand } from '@/constants/theme';

type Props = {
  label: string;
  onPress: () => void;
  loading?: boolean;
  variant?: 'primary' | 'ghost';
  disabled?: boolean;
};

// Primary action button in the Nutriforma green, pill-shaped.
export function Button({ label, onPress, loading, variant = 'primary', disabled }: Props) {
  const isPrimary = variant === 'primary';
  return (
    <Pressable
      onPress={onPress}
      disabled={disabled || loading}
      style={({ pressed }) => [
        styles.base,
        isPrimary ? styles.primary : styles.ghost,
        (pressed || disabled) && { opacity: 0.75 },
      ]}
    >
      {loading ? (
        <ActivityIndicator color={isPrimary ? '#08130c' : Brand.greenDeep} />
      ) : (
        <Text style={[styles.label, isPrimary ? styles.labelPrimary : styles.labelGhost]}>{label}</Text>
      )}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  base: { height: 52, borderRadius: 999, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 24 },
  primary: { backgroundColor: Brand.green },
  ghost: { backgroundColor: 'transparent', borderWidth: 1.5, borderColor: Brand.greenSoft },
  label: { fontSize: 16, fontWeight: '700' },
  labelPrimary: { color: '#08130c' },
  labelGhost: { color: Brand.greenDeep },
});
