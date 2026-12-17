import { StyleSheet, Text, View } from 'react-native';
import type { SessionGuide as Guide } from '@/api/plans';
import { Card } from '@/components/ui/card';
import { Reveal } from '@/components/ui/reveal';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

function effort({ zone, rpe_min: min, rpe_max: max }: Guide['intensity']): string {
  return min === max
    ? t('training.zoneEffortSingle', { zone, value: min })
    : t('training.zoneEffort', { zone, min, max });
}

// How to do an engine run session (NUTRI-107): what it is for, how hard it
// should feel and its blocks in order. Texts arrive translated from the API.
export function SessionGuide({ guide }: { guide: Guide }) {
  const c = useColors();

  return (
    <Reveal style={styles.container}>
      <Text style={[styles.summary, { color: c.ink }]}>{guide.summary}</Text>

      <Card title={t('training.intensity')}>
        <Text style={[styles.strong, { color: c.greenText }]}>{effort(guide.intensity)}</Text>
        <Text style={[styles.description, { color: c.inkMuted }]}>{guide.intensity.description}</Text>
      </Card>

      <View style={styles.blocks}>
        <Text style={[styles.sectionTitle, { color: c.ink }]} accessibilityRole="header">
          {t('training.structure')}
        </Text>
        {guide.blocks.map((block) => (
          <View key={block.key} style={[styles.block, { backgroundColor: c.surface }]} accessible>
            <View style={styles.blockHeading}>
              <Text style={[styles.strong, styles.flex, { color: c.ink }]}>{block.title}</Text>
              <Text style={[styles.minutes, { color: c.greenText }]}>
                {t('training.minutes', { minutes: block.minutes })}
              </Text>
            </View>
            <Text style={[styles.description, { color: c.inkMuted }]}>{block.description}</Text>
          </View>
        ))}
      </View>
    </Reveal>
  );
}

const styles = StyleSheet.create({
  container: { gap: Spacing.three },
  summary: Type.body,
  sectionTitle: Type.subtitle,
  strong: Type.bodyStrong,
  description: Type.secondary,
  blocks: { gap: Spacing.two },
  block: { borderRadius: Radius.md, padding: Spacing.three, gap: Spacing.one },
  blockHeading: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two },
  minutes: Type.secondaryStrong,
  flex: { flex: 1 },
});
