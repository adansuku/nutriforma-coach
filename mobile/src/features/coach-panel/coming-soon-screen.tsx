import { Ionicons } from '@expo/vector-icons';
import { StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t, type Key } from '@/i18n';
import { NAV_ITEMS } from './nav';
import { PanelPage } from './ui';

export type ComingSoonSection = 'calendar' | 'library' | 'blocks' | 'messages' | 'ai';

const BODY: Record<ComingSoonSection, Key> = {
  calendar: 'panel.soon.calendar',
  library: 'panel.soon.library',
  blocks: 'panel.soon.blocks',
  messages: 'panel.soon.messages',
  ai: 'panel.soon.ai',
};

/** Placeholder for the panel sections that arrive in later tickets. */
export function ComingSoonScreen({ section }: { section: ComingSoonSection }) {
  const c = useColors();
  const item = NAV_ITEMS.find((nav) => nav.key === section);

  return (
    <PanelPage title={item ? t(item.label) : t('panel.soon.title')} maxWidth={760}>
      <View style={[styles.card, { backgroundColor: c.surface }]}>
        <View style={[styles.icon, { backgroundColor: c.greenSoft }]}>
          <Ionicons name={item?.icon ?? 'time-outline'} size={28} color={c.greenText} />
        </View>
        <View style={[styles.chip, { backgroundColor: c.greenSoftStrong }]}>
          <Text style={[Type.label, { color: c.greenText }]}>{t('panel.soon.title')}</Text>
        </View>
        <Text style={[Type.body, styles.body, { color: c.ink }]}>{t(BODY[section])}</Text>
      </View>
    </PanelPage>
  );
}

const styles = StyleSheet.create({
  card: { borderRadius: Radius.lg, padding: Spacing.five, gap: Spacing.three, alignItems: 'center' },
  icon: { width: 64, height: 64, borderRadius: 32, alignItems: 'center', justifyContent: 'center' },
  chip: { paddingHorizontal: Spacing.three, paddingVertical: Spacing.one, borderRadius: Radius.pill },
  body: { textAlign: 'center', maxWidth: 480 },
});
