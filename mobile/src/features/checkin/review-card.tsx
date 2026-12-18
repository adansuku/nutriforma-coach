import { StyleSheet, Text, View } from 'react-native';
import type { CheckinReview, ReviewStatus } from '@/api/checkins';
import { Reveal } from '@/components/ui/reveal';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t, type Key } from '@/i18n';

const COPY: Record<ReviewStatus, { title: Key; body?: Key }> = {
  proposed: { title: 'checkin.review.proposedTitle', body: 'checkin.review.proposedBody' },
  applied: { title: 'checkin.review.appliedTitle' },
  modified: { title: 'checkin.review.modifiedTitle' },
  discarded: { title: 'checkin.review.discardedTitle', body: 'checkin.review.discardedBody' },
  superseded: { title: 'checkin.review.supersededTitle', body: 'checkin.review.supersededBody' },
};

// The applied change in plain words. delta_kcal is in percent points,
// delta_volume is a fraction.
function changes(review: CheckinReview): string[] {
  if (review.status !== 'applied' && review.status !== 'modified') return [];

  const kcal = review.delta_kcal ?? 0;
  const volume = Math.round((review.delta_volume ?? 0) * 100);
  const lines: string[] = [];
  if (kcal !== 0) {
    lines.push(t(kcal > 0 ? 'checkin.review.kcalMore' : 'checkin.review.kcalLess', { percent: Math.abs(kcal) }));
  }
  if (volume !== 0) {
    lines.push(
      t(volume > 0 ? 'checkin.review.volumeMore' : 'checkin.review.volumeLess', { percent: Math.abs(volume) }),
    );
  }

  return lines.length > 0 ? lines : [t('checkin.review.noChange')];
}

/** What the coach decided about a check-in (NUTRI-061). Coached athletes only. */
export function ReviewCard({ review, week }: { review: CheckinReview; week?: number }) {
  const c = useColors();
  const { title, body } = COPY[review.status];

  return (
    <Reveal style={[styles.card, { backgroundColor: c.surface }]}>
      {week != null && (
        <Text style={[styles.label, { color: c.inkMuted }]}>{t('checkin.review.lastWeek', { week })}</Text>
      )}
      <Text accessibilityRole="header" style={[styles.title, { color: c.ink }]}>
        {t(title)}
      </Text>
      {body && <Text style={[styles.muted, { color: c.inkMuted }]}>{t(body)}</Text>}
      {changes(review).map((line) => (
        <Text key={line} style={[styles.change, { color: c.ink }]}>
          {line}
        </Text>
      ))}
      {review.notes ? <Text style={[styles.body, { color: c.ink }]}>{review.notes}</Text> : null}
      {review.comment ? (
        <View style={[styles.comment, { backgroundColor: c.background }]}>
          <Text style={[styles.label, { color: c.inkMuted }]}>{t('checkin.review.comment')}</Text>
          <Text style={[styles.body, { color: c.ink }]}>{review.comment}</Text>
        </View>
      ) : null}
    </Reveal>
  );
}

const styles = StyleSheet.create({
  card: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  label: { ...Type.secondaryStrong, textTransform: 'uppercase', letterSpacing: 0.5 },
  title: Type.subtitle,
  muted: Type.secondary,
  change: Type.bodyStrong,
  body: Type.body,
  comment: { borderRadius: Radius.sm, padding: Spacing.two, gap: Spacing.half },
});
