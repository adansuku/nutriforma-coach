import { StyleSheet, Text, View } from 'react-native';
import Svg, { Circle } from 'react-native-svg';
import { Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = {
  /** Progress from 0 to 1; values outside the range are clamped. */
  value: number;
  size?: number;
  strokeWidth?: number;
  label?: string;
  /** Smaller second line under the label (e.g. the target). */
  sublabel?: string;
  /** Spoken label when the visible one is too terse; defaults to `label` + `sublabel`. */
  accessibilityLabel?: string;
  color?: string;
};

const clamp = (value: number) => Math.min(1, Math.max(0, value));

// Circular progress indicator with an optional centred label.
export function ProgressRing({
  value,
  size = 96,
  strokeWidth = 8,
  label,
  sublabel,
  accessibilityLabel,
  color,
}: Props) {
  const c = useColors();
  const progress = clamp(Number.isFinite(value) ? value : 0);
  const radius = (size - strokeWidth) / 2;
  const circumference = 2 * Math.PI * radius;
  const percentage = Math.round(progress * 100);

  return (
    <View
      style={[styles.wrap, { width: size, height: size }]}
      accessible
      accessibilityRole="progressbar"
      accessibilityLabel={accessibilityLabel ?? (sublabel ? `${label} ${sublabel}` : label)}
      accessibilityValue={{ min: 0, max: 100, now: percentage }}
    >
      <Svg width={size} height={size}>
        <Circle
          cx={size / 2}
          cy={size / 2}
          r={radius}
          stroke={c.track}
          strokeWidth={strokeWidth}
          fill="none"
        />
        <Circle
          cx={size / 2}
          cy={size / 2}
          r={radius}
          stroke={color ?? c.green}
          strokeWidth={strokeWidth}
          fill="none"
          strokeLinecap="round"
          strokeDasharray={`${circumference} ${circumference}`}
          strokeDashoffset={circumference * (1 - progress)}
          transform={`rotate(-90 ${size / 2} ${size / 2})`}
        />
      </Svg>
      {label ? (
        <View style={[StyleSheet.absoluteFill, styles.labelWrap]} pointerEvents="none">
          <Text style={[styles.label, { color: c.ink }]}>{label}</Text>
          {sublabel ? <Text style={[styles.sublabel, { color: c.inkMuted }]}>{sublabel}</Text> : null}
        </View>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { alignItems: 'center', justifyContent: 'center' },
  labelWrap: { alignItems: 'center', justifyContent: 'center' },
  label: { ...Type.subtitle, textAlign: 'center' },
  sublabel: { ...Type.secondary, textAlign: 'center' },
});
