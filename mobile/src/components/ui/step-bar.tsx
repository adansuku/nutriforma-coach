import { StyleSheet, View } from 'react-native';
import { Spacing } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

type Props = {
  /** Total number of steps. */
  steps: number;
  /** Current step, 1-based. */
  current: number;
};

// One segment per step, filled up to the current one. Used by the
// one-question-per-screen flows (check-in, onboarding).
export function StepBar({ steps, current }: Props) {
  const c = useColors();
  const total = Math.max(1, Math.floor(steps));
  const active = Math.min(total, Math.max(1, Math.floor(current)));

  return (
    <View
      style={styles.wrap}
      accessible
      accessibilityRole="progressbar"
      accessibilityLabel={t('common.stepOf', { current: active, total })}
      accessibilityValue={{ min: 1, max: total, now: active }}
    >
      {Array.from({ length: total }, (_, index) => (
        <View
          key={index}
          style={[styles.segment, { backgroundColor: index < active ? c.green : c.track }]}
        />
      ))}
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { flexDirection: 'row', gap: Spacing.one, width: '100%' },
  segment: { flex: 1, height: 4, borderRadius: 2 },
});
