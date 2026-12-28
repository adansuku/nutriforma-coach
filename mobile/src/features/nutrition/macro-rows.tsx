import { StyleSheet, Text, View } from 'react-native';
import { ProgressBar } from '@/components/ui/progress-bar';
import { Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

export type MacroItem = {
  /** «Proteína». */
  label: string;
  /** Already formatted with its unit: «95 / 150 g» or «20 g». */
  value: string;
  /** Read by screen readers instead of `value` («95 de 150 g»). */
  accessibleValue?: string;
  /** 0–1 against the day target; omitted when there is no target (a recipe). */
  progress?: number;
};

// The one way macros are shown (audit B46): Comidas (consumed vs target, with
// bars) and the recipe detail (per serving, no target) use the same rows, name
// on the left and amount on the right.
export function MacroRows({ items }: { items: MacroItem[] }) {
  const c = useColors();

  return (
    <View style={styles.list}>
      {items.map((item) => (
        <View key={item.label} style={styles.item}>
          <View
            style={styles.row}
            accessible
            accessibilityLabel={t('ui.metric', { label: item.label, value: item.accessibleValue ?? item.value })}
          >
            <Text style={[styles.label, { color: c.ink }]}>{item.label}</Text>
            <Text style={[styles.value, { color: c.ink }]}>{item.value}</Text>
          </View>
          {item.progress === undefined ? null : <ProgressBar value={item.progress} />}
        </View>
      ))}
    </View>
  );
}

const styles = StyleSheet.create({
  list: { gap: Spacing.three },
  item: { gap: Spacing.one },
  row: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'baseline', gap: Spacing.two },
  label: { ...Type.secondaryStrong, flex: 1 },
  value: Type.secondaryStrong,
});
