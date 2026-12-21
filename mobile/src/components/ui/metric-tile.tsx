import { StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

type Props = {
  /** Plain-language name ("Series", "Peso"), 15 px. */
  label: string;
  /** Already formatted value with its unit ("4 × 6", "60 kg"). */
  value: string;
  /** The tile sits inside a surface card: it takes the background fill. */
  onSurface?: boolean;
};

// One data tile (sets, reps, weight, time). Label and value both wrap: a long
// value grows the tile instead of being cut. Read as "Peso: 60 kg".
export function MetricTile({ label, value, onSurface }: Props) {
  const c = useColors();

  return (
    <View
      accessible
      accessibilityLabel={t('ui.metric', { label, value })}
      style={[styles.tile, { backgroundColor: onSurface ? c.background : c.surface }]}
    >
      <Text style={[styles.label, { color: c.inkMuted }]}>{label}</Text>
      <Text style={[styles.value, { color: c.ink }]}>{value}</Text>
    </View>
  );
}

/** Wraps tiles to as many lines as the width needs; each tile at least ~120 px. */
export function MetricRow({ children }: { children: React.ReactNode }) {
  return <View style={styles.row}>{children}</View>;
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.two },
  tile: {
    flexGrow: 1,
    flexBasis: 120,
    borderRadius: Radius.md,
    paddingHorizontal: Spacing.three,
    paddingVertical: Spacing.two + Spacing.one,
    gap: Spacing.one,
  },
  label: Type.secondary,
  value: Type.subtitle,
});
