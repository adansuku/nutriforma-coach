import { Ionicons } from '@expo/vector-icons';
import { StyleSheet, Text, View } from 'react-native';
import Animated from 'react-native-reanimated';
import type { Compliance, ComplianceDay, ComplianceStatus, ComplianceWeek } from '@/api/measurements';
import { Card } from '@/components/ui/card';
import { Radius, Spacing, Type } from '@/constants/theme';
import { WEEKDAY_KEYS, parseIsoDate, weekdayInitial } from '@/features/hoy/hoy';
import { dayMonth } from '@/features/progress/labels';
import { useColors } from '@/hooks/use-colors';
import { useMotion } from '@/hooks/use-motion';
import { t, type Key } from '@/i18n';

const STATUS_KEYS: Record<ComplianceStatus, Key> = {
  fulfilled: 'compliance.dayFulfilled',
  missed: 'compliance.dayMissed',
  pending: 'compliance.dayPending',
  none: 'compliance.dayNone',
  future: 'compliance.dayFuture',
};

function weekdayName(iso: string): string {
  return t(WEEKDAY_KEYS[(parseIsoDate(iso).getDay() + 6) % 7]);
}

/** Text equivalent of one dot, so status never depends on colour alone. */
export function dayLabel(day: ComplianceDay): string {
  return t(STATUS_KEYS[day.status], { weekday: weekdayName(day.date) });
}

// Mon-Sun dots. Each dot carries an icon besides its colour: check = done,
// cross = missed, hollow = pending / upcoming, dash = no plan. A missed day is
// the muted `missed` tone, never the red of errors: it informs, not punishes.
const ICONS: Record<ComplianceStatus, keyof typeof Ionicons.glyphMap | null> = {
  fulfilled: 'checkmark',
  missed: 'close',
  pending: null,
  none: 'remove',
  future: null,
};

const ICON_SIZE = 18;

export function WeekDots({ days }: { days: ComplianceDay[] }) {
  const c = useColors();

  return (
    <View
      accessible
      accessibilityLabel={t('compliance.weekLabel', { days: days.map(dayLabel).join(', ') })}
      style={styles.dots}
    >
      {days.map((day) => {
        const filled = day.status === 'fulfilled';
        const missed = day.status === 'missed';

        return (
          <View key={day.date} style={styles.dotCell}>
            <View
              testID={`compliance-dot-${day.status}`}
              style={[
                styles.dot,
                filled && { backgroundColor: c.green, borderColor: c.green },
                missed && { borderColor: c.missed, borderWidth: 2 },
                day.status === 'pending' && { borderColor: c.green, borderWidth: 2 },
                (day.status === 'none' || day.status === 'future') && { borderColor: c.border },
              ]}
            >
              {ICONS[day.status] ? (
                <Ionicons
                  name={ICONS[day.status]!}
                  size={ICON_SIZE}
                  color={filled ? c.onGreen : missed ? c.missed : c.inkMuted}
                  importantForAccessibility="no"
                />
              ) : null}
            </View>
            <Text style={[styles.initial, { color: c.inkMuted }]} importantForAccessibility="no">
              {weekdayInitial(day.date)}
            </Text>
          </View>
        );
      })}
    </View>
  );
}

type StreakProps = {
  compliance: Compliance | undefined;
  /**
   * The day was just completed or the streak grew (NUTRI-113, B15): the count
   * pops in. Nothing moves under Reduce Motion; Hoy's notice says it in words.
   */
  celebrate?: boolean;
};

// Hoy block: only with real data. A zero streak gets an encouraging line
// instead of a bare title, and still shows the week dots.
export function StreakBlock({ compliance, celebrate = false }: StreakProps) {
  const c = useColors();
  const motion = useMotion();
  if (!compliance?.has_data) return null;

  const { streak, week } = compliance;

  return (
    <Card title={t('compliance.streakTitle')}>
      {streak > 0 ? (
        // A new key remounts the count, so the pop runs each time a celebration starts.
        <Animated.View
          key={celebrate ? 'celebrate' : 'still'}
          testID="streak-count"
          entering={celebrate ? motion.entering.pop : undefined}
          style={styles.count}
        >
          <Text style={[styles.streak, { color: c.greenText }]}>
            {streak === 1 ? t('compliance.streakDay') : t('compliance.streakDays', { count: streak })}
          </Text>
        </Animated.View>
      ) : (
        <View style={styles.zero}>
          <Text style={[styles.zeroTitle, { color: c.ink }]}>{t('compliance.streakZeroTitle')}</Text>
          <Text style={[styles.muted, { color: c.inkMuted }]}>{t('compliance.streakZeroBody')}</Text>
        </View>
      )}
      {week.length > 0 && <WeekDots days={week} />}
    </Card>
  );
}

function barLabel(week: ComplianceWeek): string {
  const date = dayMonth(week.week_start);

  return week.percent === null
    ? t('compliance.weekNoDays', { date })
    : t('compliance.weekPercent', { date, percent: week.percent });
}

// Progress blocks: one row per week (date, % or «Sin plan», bar) and the
// workouts done. Always the last 8 weeks (backend `Compliance::WEEKS`), whatever
// range the charts show; the Progress screen titles the section «Últimas 8
// semanas» (C15). The workouts card lists every week of that window, so its
// rows add up to its total. Nothing when the request failed: the empty copy is
// only for a confirmed no-data.
export function ComplianceBlocks({ compliance }: { compliance: Compliance | undefined }) {
  const c = useColors();
  if (!compliance) return null;

  if (!compliance.has_data) {
    return (
      <Card title={t('compliance.emptyTitle')}>
        <Text style={[styles.muted, { color: c.inkMuted }]}>{t('compliance.emptyBody')}</Text>
      </Card>
    );
  }

  const { weeks, workouts_done: total } = compliance;

  return (
    <>
      <Card title={t('compliance.weeklyTitle')}>
        <Text style={[styles.muted, { color: c.inkMuted }]}>{t('compliance.weeklyHint')}</Text>
        <View style={styles.bars}>
          {weeks.map((week) => (
            <View key={week.week_start} accessible accessibilityLabel={barLabel(week)} style={styles.barRow}>
              <View style={styles.barHead}>
                <Text style={[styles.muted, { color: c.inkMuted }]}>{dayMonth(week.week_start)}</Text>
                <Text style={[styles.barValue, { color: week.percent === null ? c.inkMuted : c.ink }]}>
                  {week.percent === null
                    ? t('compliance.weekNoPlan')
                    : t('compliance.weekPercentShort', { percent: week.percent })}
                </Text>
              </View>
              <View style={[styles.track, { backgroundColor: c.track }]}>
                {week.percent !== null && (
                  <View
                    testID="compliance-bar-fill"
                    style={[styles.fill, { backgroundColor: c.green, width: `${Math.max(0, Math.min(100, week.percent))}%` }]}
                  />
                )}
              </View>
            </View>
          ))}
        </View>
      </Card>

      <Card title={t('compliance.workoutsTitle')}>
        <Text style={[styles.streak, { color: c.ink }]}>
          {total === 1 ? t('compliance.workoutsTotalOne') : t('compliance.workoutsTotal', { count: total })}
        </Text>
        {weeks.map((week) => (
          <View key={week.week_start} style={styles.workoutRow}>
            <Text style={[styles.muted, { color: c.inkMuted }]}>{dayMonth(week.week_start)}</Text>
            <Text style={[styles.muted, { color: week.workouts_planned > 0 ? c.ink : c.inkMuted }]}>
              {week.workouts_planned > 0
                ? t('compliance.workoutsWeek', { done: week.workouts_done, planned: week.workouts_planned })
                : t('compliance.workoutsWeekNone')}
            </Text>
          </View>
        ))}
      </Card>
    </>
  );
}

const DOT = 32;

const styles = StyleSheet.create({
  streak: Type.title,
  count: { alignSelf: 'flex-start' },
  zero: { gap: Spacing.one },
  zeroTitle: Type.bodyStrong,
  muted: Type.secondary,
  dots: { flexDirection: 'row', justifyContent: 'space-between' },
  dotCell: { alignItems: 'center', gap: Spacing.one },
  dot: {
    width: DOT,
    height: DOT,
    borderRadius: Radius.pill,
    borderWidth: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  initial: Type.secondaryStrong,
  bars: { gap: Spacing.three },
  barRow: { gap: Spacing.one },
  barHead: { flexDirection: 'row', justifyContent: 'space-between', gap: Spacing.two },
  barValue: Type.secondaryStrong,
  track: { width: '100%', height: Spacing.two, borderRadius: Radius.pill, overflow: 'hidden' },
  fill: { height: '100%', borderRadius: Radius.pill },
  workoutRow: { flexDirection: 'row', justifyContent: 'space-between', flexWrap: 'wrap', columnGap: Spacing.two },
});
