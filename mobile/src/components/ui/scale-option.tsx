import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

type Props = {
  label: string;
  /** 1-based position of this option in the scale. */
  level: number;
  /** Number of levels in the scale (5 for the documented 1–5 scales). */
  levels?: number;
  selected: boolean;
  onPress: () => void;
};

// One option of a 1–5 scale: text plus level bars, never a bare number.
export function ScaleOption({ label, level, levels = 5, selected, onPress }: Props) {
  const c = useColors();
  const filled = Math.min(levels, Math.max(1, level));
  const bars = Array.from({ length: levels }, (_, index) => index < filled);

  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="radio"
      accessibilityLabel={t('common.scaleOption', { label, level: filled, total: levels })}
      accessibilityState={{ selected }}
      style={({ pressed }) => [
        styles.row,
        { backgroundColor: selected ? c.greenSoftStrong : c.surface },
        pressed && styles.dimmed,
      ]}
    >
      <Text style={[styles.label, { color: selected ? c.greenText : c.ink }]}>
        {label}
      </Text>
      <View style={styles.bars} accessibilityElementsHidden importantForAccessibility="no-hide-descendants">
        {bars.map((active, index) => (
          <View
            key={index}
            style={[
              styles.bar,
              { height: 6 + index * 3 },
              { backgroundColor: active ? c.green : c.track },
            ]}
          />
        ))}
      </View>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  row: {
    minHeight: 52,
    borderRadius: Radius.md,
    paddingHorizontal: Spacing.three,
    paddingVertical: Spacing.two,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    gap: Spacing.two,
  },
  label: { ...Type.bodyMedium, flexShrink: 1 },
  bars: { flexDirection: 'row', alignItems: 'flex-end', gap: 3 },
  bar: { width: 6, borderRadius: 2 },
  dimmed: { opacity: 0.85 },
});
