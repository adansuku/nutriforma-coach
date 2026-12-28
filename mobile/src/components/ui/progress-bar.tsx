import { StyleSheet, View } from 'react-native';
import { Radius } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = {
  /** Progress from 0 to 1; values outside the range are clamped. */
  value: number;
  height?: number;
  label?: string;
  color?: string;
};

// Horizontal progress bar on the documented `track` background.
export function ProgressBar({
  value,
  height = 8,
  label,
  color,
}: Props) {
  const c = useColors();
  const progress = Math.min(1, Math.max(0, Number.isFinite(value) ? value : 0));

  return (
    <View
      style={[styles.track, { height, borderRadius: height / 2, backgroundColor: c.track }]}
      accessible
      accessibilityRole="progressbar"
      accessibilityLabel={label}
      accessibilityValue={{ min: 0, max: 100, now: Math.round(progress * 100) }}
    >
      <View
        style={[
          styles.fill,
          { width: `${progress * 100}%`, backgroundColor: color ?? c.green, borderRadius: height / 2 },
        ]}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  track: { overflow: 'hidden', width: '100%' },
  fill: { height: '100%', borderRadius: Radius.pill },
});
