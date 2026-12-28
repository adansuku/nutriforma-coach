import { StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

type Props = {
  body: string;
  /** Already formatted time ("10:42", "ayer · 18:05"). */
  time: string;
  /** Sent by the athlete: right aligned, greenSoftStrong. */
  mine: boolean;
  /** Who wrote a message that is not mine (coach name); spoken, not shown. */
  author?: string;
  /** Extra content under the text (an anchor link to a session or meal). */
  children?: React.ReactNode;
};

// One chat bubble: mine on the right in greenSoftStrong, theirs on the left in
// surface, the corner next to the sender tightened. The time sits under the
// text at 15 px. Read as one sentence ("Tú: Hecho. 10:42").
export function MessageBubble({ body, time, mine, author, children }: Props) {
  const c = useColors();
  const label = mine
    ? t('ui.bubbleMine', { body, time })
    : t('ui.bubbleTheirs', { name: author ?? t('messages.fromCoach'), body, time });

  return (
    <View style={[styles.row, mine ? styles.mine : styles.theirs]}>
      <View
        style={[
          styles.bubble,
          mine ? styles.cornerMine : styles.cornerTheirs,
          { backgroundColor: mine ? c.greenSoftStrong : c.surface },
        ]}
      >
        <View accessible accessibilityLabel={label} style={styles.copy}>
          <Text style={[styles.body, { color: c.ink }]}>{body}</Text>
          <Text style={[styles.time, { color: c.inkMuted }, mine && styles.timeMine]}>{time}</Text>
        </View>
        {children}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row' },
  mine: { justifyContent: 'flex-end' },
  theirs: { justifyContent: 'flex-start' },
  bubble: {
    maxWidth: '85%',
    borderRadius: Radius.lg,
    paddingHorizontal: Spacing.three,
    paddingVertical: Spacing.two + Spacing.one,
    gap: Spacing.two,
  },
  cornerMine: { borderBottomRightRadius: Spacing.one },
  cornerTheirs: { borderBottomLeftRadius: Spacing.one },
  copy: { gap: Spacing.one },
  body: Type.body,
  time: Type.secondary,
  timeMine: { textAlign: 'right' },
});
