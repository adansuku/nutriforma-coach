import { StyleSheet, Text, View } from 'react-native';
import Svg, { Circle, Path } from 'react-native-svg';
import type { ProgressPoint } from '@/api/measurements';
import { Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// Points are inset by the dot radius (plus a hair for antialiasing) so the
// first, last, highest and lowest dots are not clipped by the viewBox.
const DOT_RADIUS = 3;
const INSET = DOT_RADIUS + 1;

type Props = {
  data: ProgressPoint[];
  color: string;
  height?: number;
};

// Simple SVG line chart: scales values to the container's box, no axes/
// tooltips/interactivity. Handles the empty and single-point edge cases
// explicitly rather than letting the path math divide by zero.
export function LineChart({ data, color, height = 100 }: Props) {
  const c = useColors();

  if (data.length === 0) {
    return (
      <View style={[styles.empty, { height }]}>
        <Text style={[styles.emptyText, { color: c.inkMuted }]}>{t('progress.chartNoData')}</Text>
      </View>
    );
  }

  const width = 300; // Svg viewBox is scaled to the container by width="100%".
  const values = data.map((p) => p.value);
  const min = Math.min(...values);
  const max = Math.max(...values);
  const range = max - min || 1; // avoid /0 when every value is identical

  const points = data.map((p, i) => {
    const x = data.length === 1 ? width / 2 : INSET + (i / (data.length - 1)) * (width - 2 * INSET);
    const y = height - INSET - ((p.value - min) / range) * (height - 2 * INSET);
    return { x, y };
  });

  const path = points.map((p, i) => `${i === 0 ? 'M' : 'L'} ${p.x} ${p.y}`).join(' ');

  return (
    <Svg width="100%" height={height} viewBox={`0 0 ${width} ${height}`}>
      {points.length > 1 && <Path d={path} stroke={color} strokeWidth={2} fill="none" />}
      {points.map((p, i) => (
        <Circle key={i} cx={p.x} cy={p.y} r={DOT_RADIUS} fill={color} />
      ))}
    </Svg>
  );
}

const styles = StyleSheet.create({
  empty: { alignItems: 'center', justifyContent: 'center' },
  emptyText: Type.secondary,
});
