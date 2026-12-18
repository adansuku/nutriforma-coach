import { StyleSheet, Text, View } from 'react-native';
import type { Compliance, ComplianceDay, ComplianceStatus, ComplianceWeek } from '@/api/measurements';
import { Card } from '@/components/ui/card';
import { Radius, Spacing, Type } from '@/constants/theme';
import { WEEKDAY_KEYS, longDate, parseIsoDate, weekdayInitial } from '@/features/hoy/hoy';
import { useColors } from '@/hooks/use-colors';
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

function shortDate(iso: string): string {
  const date = parseIsoDate(iso);

  return longDate(date).replace(/^\S+\s/, '');
}

// Mon-Sun dots. Each dot carries a glyph besides its colour: check = done,
// cross = missed, hollow = pending / upcoming, dash = no plan.
export function WeekDots({ days }: { days: ComplianceDay[] }) {
  const c = useColors();
  const glyph: Record<ComplianceStatus, string> = {
    fulfilled: '✓',
    missed: '✕',
    pending: '',
    none: '–',
    future: '',
  };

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
                missed && { borderColor: c.danger },
                day.status === 'pending' && { borderColor: c.green, borderWidth: 2 },
                (day.status === 'none' || day.status === 'future') && { borderColor: c.border },
              ]}
            >
              <Text
                style={[styles.glyph, { color: filled ? c.onGreen : missed ? c.danger : c.inkMuted }]}
                importantForAccessibility="no"
              >
                {glyph[day.status]}
              </Text>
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

// Hoy block: only with real data; a zero streak still shows the week dots.
export function StreakBlock({ compliance }: { compliance: Compliance | undefined }) {
  const c = useColors();
  if (!compliance?.has_data) return null;

  const { streak, week } = compliance;

  return (
    <Card title={t('compliance.streakTitle')}>
      {streak > 0 && (
        <Text style={[styles.streak, { color: c.greenText }]}>
          {streak === 1 ? t('compliance.streakDay') : t('compliance.streakDays', { count: streak })}
        </Text>
      )}
      {week.length > 0 && <WeekDots days={week} />}
    </Card>
  );
}

function barLabel(week: ComplianceWeek): string {
  const date = shortDate(week.week_start);

  return week.percent === null
    ? t('compliance.weekNoDays', { date })
    : t('compliance.weekPercent', { date, percent: week.percent });
}

// Progress blocks: weekly % bars (last 8 weeks) and workouts done. Nothing
// when the request failed: the empty copy is only for a confirmed no-data.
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
        <View style={styles.bars}>
          {weeks.map((week) => (
            <View
              key={week.week_start}
              accessible
              accessibilityLabel={barLabel(week)}
              style={styles.barCell}
            >
              <Text style={[styles.barValue, { color: c.inkMuted }]}>
                {week.percent === null ? '–' : `${week.percent}%`}
              </Text>
              <View style={[styles.track, { backgroundColor: c.track }]}>
                {week.percent !== null && (
                  <View
                    testID="compliance-bar-fill"
                    style={[styles.fill, { backgroundColor: c.green, height: `${Math.max(0, Math.min(100, week.percent))}%` }]}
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
        {weeks
          .filter((week) => week.workouts_planned > 0)
          .map((week) => (
            <View key={week.week_start} style={styles.workoutRow}>
              <Text style={[styles.muted, { color: c.inkMuted }]}>{shortDate(week.week_start)}</Text>
              <Text style={[styles.muted, { color: c.ink }]}>
                {t('compliance.workoutsWeek', { done: week.workouts_done, planned: week.workouts_planned })}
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
  glyph: { ...Type.label },
  initial: Type.label,
  bars: { flexDirection: 'row', alignItems: 'flex-end', gap: Spacing.two },
  barCell: { flex: 1, alignItems: 'center', gap: Spacing.one },
  barValue: Type.label,
  track: { width: '100%', height: 96, borderRadius: Radius.sm, justifyContent: 'flex-end', overflow: 'hidden' },
  fill: { width: '100%' },
  workoutRow: { flexDirection: 'row', justifyContent: 'space-between' },
});
