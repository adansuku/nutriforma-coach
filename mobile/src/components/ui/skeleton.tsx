import { useEffect } from 'react';
import { StyleSheet, View, type DimensionValue, type StyleProp, type ViewStyle } from 'react-native';
import Animated, {
  cancelAnimation,
  useAnimatedStyle,
  useReducedMotion,
  useSharedValue,
  withRepeat,
  withTiming,
} from 'react-native-reanimated';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

type BlockProps = {
  width?: DimensionValue;
  height?: number;
  radius?: number;
  /** Block sits on the page background (a list row) instead of a surface card. */
  onBackground?: boolean;
  style?: StyleProp<ViewStyle>;
};

/** One grey placeholder shape. Compose them inside `Skeleton`. */
export function SkeletonBlock({ width = '100%', height = Type.body.lineHeight, radius = Radius.sm, onBackground, style }: BlockProps) {
  const c = useColors();
  return (
    <View style={[{ width, height, borderRadius: radius, backgroundColor: onBackground ? c.surface : c.track }, style]} />
  );
}

type SkeletonProps = { children: React.ReactNode; style?: StyleProp<ViewStyle> };

/**
 * Accessible loading container: announced once as "Cargando…" (busy), its
 * shapes are hidden from screen readers. A slow, subtle pulse; static under
 * Reduce Motion.
 */
export function Skeleton({ children, style }: SkeletonProps) {
  const reduceMotion = useReducedMotion();
  const opacity = useSharedValue(1);
  const animated = useAnimatedStyle(() => ({ opacity: opacity.get() }));

  useEffect(() => {
    if (reduceMotion) return;
    opacity.set(withRepeat(withTiming(0.55, { duration: 900 }), -1, true));
    return () => cancelAnimation(opacity);
  }, [reduceMotion, opacity]);

  return (
    <Animated.View
      accessible
      accessibilityLabel={t('common.loading')}
      accessibilityState={{ busy: true }}
      style={[styles.stack, style, reduceMotion ? null : animated]}
    >
      {children}
    </Animated.View>
  );
}

/** A surface card in loading: title line and two text lines. */
export function SkeletonCard({ lines = 2 }: { lines?: number }) {
  const c = useColors();
  return (
    <Skeleton>
      <View style={[styles.card, { backgroundColor: c.surface }]}>
        <SkeletonBlock width="60%" height={Type.subtitle.lineHeight} />
        {Array.from({ length: lines }, (_, index) => (
          <SkeletonBlock key={index} width={index === lines - 1 ? '75%' : '100%'} />
        ))}
      </View>
    </Skeleton>
  );
}

/** `rows` list rows in loading (notices, meals, exercises). */
export function SkeletonList({ rows = 3 }: { rows?: number }) {
  const c = useColors();
  return (
    <Skeleton>
      {Array.from({ length: rows }, (_, index) => (
        <View key={index} style={[styles.row, { backgroundColor: c.surface }]}>
          <SkeletonBlock width={40} height={40} radius={Radius.pill} />
          <View style={styles.rowText}>
            <SkeletonBlock width="70%" />
            <SkeletonBlock width="40%" height={Type.secondary.lineHeight} />
          </View>
        </View>
      ))}
    </Skeleton>
  );
}

/** A highlighted figure in loading (kcal, weight): label plus a big number. */
export function SkeletonMetric() {
  return (
    <Skeleton>
      <SkeletonBlock width="35%" height={Type.secondary.lineHeight} onBackground />
      <SkeletonBlock width="50%" height={Type.metric.lineHeight} onBackground />
    </Skeleton>
  );
}

const styles = StyleSheet.create({
  stack: { gap: Spacing.two },
  card: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  row: { flexDirection: 'row', alignItems: 'center', gap: Spacing.three, borderRadius: Radius.md, padding: Spacing.three, minHeight: 72 },
  rowText: { flex: 1, gap: Spacing.two },
});
