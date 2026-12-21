import { Ionicons } from '@expo/vector-icons';
import { StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { Reveal } from './reveal';

export type NoticeTone = 'success' | 'info' | 'danger';

type Props = {
  message: string;
  tone?: NoticeTone;
  title?: string;
};

const ICONS: Record<NoticeTone, keyof typeof Ionicons.glyphMap> = {
  success: 'checkmark-circle',
  info: 'information-circle',
  danger: 'alert-circle',
};

// Feedback after an action, in place (saved, will apply next plan, could not
// save). Fades in with Reveal and is announced: politely, or as an alert for
// danger. Text stays ink for contrast; the tone lives in the fill and icon.
export function InlineNotice({ message, tone = 'info', title }: Props) {
  const c = useColors();
  const palette = {
    success: { background: c.greenSoft, icon: c.greenText },
    info: { background: c.surface, icon: c.inkMuted },
    danger: { background: c.dangerSoft, icon: c.dangerText },
  }[tone];

  return (
    <Reveal>
      <View
        accessible
        accessibilityRole={tone === 'danger' ? 'alert' : 'text'}
        accessibilityLiveRegion="polite"
        accessibilityLabel={title ? `${title}. ${message}` : message}
        style={[styles.box, { backgroundColor: palette.background }]}
      >
        <Ionicons name={ICONS[tone]} size={22} color={palette.icon} />
        <View style={styles.copy}>
          {title ? <Text style={[styles.title, { color: c.ink }]}>{title}</Text> : null}
          <Text style={[styles.message, { color: c.ink }]}>{message}</Text>
        </View>
      </View>
    </Reveal>
  );
}

const styles = StyleSheet.create({
  box: { flexDirection: 'row', gap: Spacing.two, alignItems: 'flex-start', borderRadius: Radius.md, padding: Spacing.three },
  copy: { flex: 1, gap: Spacing.one },
  title: Type.bodyStrong,
  message: Type.secondary,
});
