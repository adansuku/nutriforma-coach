import { Pressable, StyleSheet, Text, View } from 'react-native';
import Animated, { useAnimatedStyle, useSharedValue, withTiming } from 'react-native-reanimated';
import type { NutritionDay } from '@/api/plans';
import { useFocusRing } from '@/components/ui/focus-ring';
import { Pressed, Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { longDate, parseIsoDate, weekdayInitial } from '@/features/hoy/hoy';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useMotion } from '@/hooks/use-motion';

type Props = {
  days: NutritionDay[];
  selected: number;
  /** Plan day that is today, marked with a dot; null outside the plan week. */
  today: number | null;
  onSelect: (day: number) => void;
};

// Seven-day selector of Comida del día (NUTRI-023, canvas §5.3): one pill per
// plan day, in plan order, labelled with the weekday initial of its real date
// and the day of the month. Screen readers hear a tab list (B44): each day is
// a tab with its full date and the selected state.
export function DaySelector({ days, selected, today, onSelect }: Props) {
  return (
    <View style={styles.row} accessibilityRole="tablist" accessibilityLabel={t('nutrition.daySelector')}>
      {days.map((item) => (
        <DayChip
          key={item.day}
          date={item.date}
          selected={item.day === selected}
          isToday={item.day === today}
          onPress={() => onSelect(item.day)}
        />
      ))}
    </View>
  );
}

type ChipProps = {
  date: string;
  selected: boolean;
  isToday: boolean;
  onPress: () => void;
};

// The pressed pill pops (`Motion.fast`) into its selected colours; with
// Reduce Motion on it only swaps colours.
function DayChip({ date, selected, isToday, onPress }: ChipProps) {
  const c = useColors();
  const motion = useMotion();
  const focus = useFocusRing();
  const scale = useSharedValue(1);
  const animatedStyle = useAnimatedStyle(() => ({ transform: [{ scale: scale.get() }] }));
  const fullDate = longDate(parseIsoDate(date));

  const press = () => {
    if (!selected && !motion.reduceMotion) {
      scale.set(0.9);
      scale.set(withTiming(1, motion.timing('fast')));
    }
    onPress();
  };

  return (
    <Pressable
      onPress={press}
      accessibilityRole="tab"
      accessibilityLabel={isToday ? t('nutrition.dayToday', { date: fullDate }) : fullDate}
      accessibilityState={{ selected }}
      style={({ pressed }) => [styles.target, pressed && !selected && styles.pressed, focus.ring]}
      onFocus={focus.onFocus}
      onBlur={focus.onBlur}
    >
      <Animated.View
        style={[
          styles.pill,
          { backgroundColor: selected ? c.green : c.surface },
          animatedStyle,
        ]}
      >
        <Text style={[styles.initial, { color: selected ? c.onGreen : c.ink }]}>{weekdayInitial(date)}</Text>
        <Text style={[styles.number, { color: selected ? c.onGreen : c.inkMuted }]}>
          {parseIsoDate(date).getDate()}
        </Text>
        <View
          style={[styles.dot, { backgroundColor: isToday ? (selected ? c.onGreen : c.green) : 'transparent' }]}
        />
      </Animated.View>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', gap: Spacing.one },
  target: { flex: 1, minHeight: TouchTarget },
  pill: {
    alignItems: 'center',
    justifyContent: 'center',
    gap: Spacing.half,
    borderRadius: Radius.md,
    paddingVertical: Spacing.two,
  },
  // Body size, not 15 px: the initial is the pill's main label (B44).
  initial: Type.bodyStrong,
  number: Type.secondaryStrong,
  dot: { width: 5, height: 5, borderRadius: Radius.pill },
  pressed: Pressed,
});
