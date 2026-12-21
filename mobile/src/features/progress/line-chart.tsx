import { StyleSheet, Text, View } from 'react-native';
import Svg, { Circle, Line, Path } from 'react-native-svg';
import type { ProgressPoint } from '@/api/measurements';
import { Spacing, Type } from '@/constants/theme';
import { dayMonth } from '@/features/progress/labels';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// Points are inset by the dot radius (plus a hair for antialiasing) so the
// first, last, highest and lowest dots are not clipped by the viewBox.
const DOT_RADIUS = 3;
const LAST_DOT_RADIUS = 5;
const INSET = LAST_DOT_RADIUS + 1;
const WIDTH = 300; // Svg viewBox is scaled to the container by width="100%".

type Props = {
  data: ProgressPoint[];
  color: string;
  height?: number;
  /** Value with its unit («78,4 kg», «3,5 de 5»); plain number by default. */
  formatValue?: (value: number) => string;
};

// Minimal readable line chart (C17): first and last value with unit above,
// a baseline as the only axis, first and last date below. No tooltips. The
// empty and single-point cases are explicit, never a division by zero.
export function LineChart({ data, color, height = 100, formatValue = String }: Props) {
  const c = useColors();

  if (data.length === 0) {
    return (
      <View style={[styles.empty, { height }]}>
        <Text style={[styles.muted, { color: c.inkMuted }]}>{t('progress.chartNoData')}</Text>
      </View>
    );
  }

  const values = data.map((p) => p.value);
  const min = Math.min(...values);
  const max = Math.max(...values);
  const range = max - min || 1; // avoid /0 when every value is identical

  const points = data.map((p, i) => {
    const x = data.length === 1 ? WIDTH / 2 : INSET + (i / (data.length - 1)) * (WIDTH - 2 * INSET);
    const y = data.length === 1 || max === min
      ? height / 2
      : height - INSET - ((p.value - min) / range) * (height - 2 * INSET);
    return { x, y };
  });

  const path = points.map((p, i) => `${i === 0 ? 'M' : 'L'} ${p.x} ${p.y}`).join(' ');
  const first = data[0];
  const last = data[data.length - 1];
  const single = data.length === 1;

  return (
    <View style={styles.wrap}>
      <View style={[styles.row, single && styles.center]}>
        {!single && <Text style={[styles.muted, { color: c.inkMuted }]}>{formatValue(first.value)}</Text>}
        <Text style={[styles.strong, { color: c.ink }]}>{formatValue(last.value)}</Text>
      </View>
      <Svg width="100%" height={height} viewBox={`0 0 ${WIDTH} ${height}`}>
        <Line x1={0} y1={height - 1} x2={WIDTH} y2={height - 1} stroke={c.track} strokeWidth={2} />
        {points.length > 1 && <Path d={path} stroke={color} strokeWidth={2} fill="none" />}
        {points.map((p, i) => (
          <Circle key={i} cx={p.x} cy={p.y} r={i === points.length - 1 ? LAST_DOT_RADIUS : DOT_RADIUS} fill={color} />
        ))}
      </Svg>
      <View style={[styles.row, single && styles.center]}>
        {!single && <Text style={[styles.muted, { color: c.inkMuted }]}>{dayMonth(first.date)}</Text>}
        <Text style={[styles.muted, { color: c.inkMuted }]}>{dayMonth(last.date)}</Text>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: Spacing.one },
  row: { flexDirection: 'row', justifyContent: 'space-between', gap: Spacing.two },
  center: { justifyContent: 'center' },
  empty: { alignItems: 'center', justifyContent: 'center' },
  muted: Type.secondary,
  strong: Type.secondaryStrong,
});
