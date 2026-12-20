import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t, type Key } from '@/i18n';

type Props = {
  /** Selected effort 1–10, or null before the user picks. */
  value: number | null;
  onChange: (value: number) => void;
  /** Name of the group for screen readers; defaults to "Esfuerzo". */
  label?: string;
  disabled?: boolean;
};

const BANDS = [1, 2, 3, 4, 5] as const;
const BAND_WORDS: Key[] = [
  'ui.effort.band.veryEasy',
  'ui.effort.band.easy',
  'ui.effort.band.moderate',
  'ui.effort.band.hard',
  'ui.effort.band.max',
];

/** Plain-language word for an effort level: 1–2 Muy suave … 9–10 Máximo. */
export function effortWord(level: number): string {
  const band = Math.min(5, Math.max(1, Math.ceil(level / 2)));
  return t(BAND_WORDS[band - 1]);
}

// Session effort 1–10 (RPE) for every age: five rows with a word ("Duro"),
// each holding its two numbers with a level bar. Never a bare number: each
// option is read as "7 de 10, Duro". Radio semantics, one choice.
export function EffortScale({ value, onChange, label, disabled }: Props) {
  const c = useColors();

  return (
    <View style={styles.wrap}>
      <View accessibilityRole="radiogroup" accessibilityLabel={label ?? t('ui.effort.label')} style={styles.rows}>
        {BANDS.map((band) => {
          const levels = [band * 2 - 1, band * 2];
          const active = value !== null && levels.includes(value);
          return (
            <View key={band} style={[styles.row, { backgroundColor: active ? c.greenSoftStrong : c.surface }]}>
              <Text style={[styles.word, { color: active ? c.greenText : c.ink }]}>{effortWord(band * 2)}</Text>
              {levels.map((level) => {
                const selected = value === level;
                const fg = selected ? c.onGreen : c.ink;
                return (
                  <Pressable
                    key={level}
                    onPress={() => onChange(level)}
                    disabled={disabled}
                    accessibilityRole="radio"
                    accessibilityLabel={t('ui.effort.option', { level, word: effortWord(level) })}
                    accessibilityState={{ selected, checked: selected, disabled: Boolean(disabled) }}
                    style={({ pressed }) => [
                      styles.option,
                      { backgroundColor: selected ? c.green : c.background },
                      (pressed || disabled) && styles.dimmed,
                    ]}
                  >
                    <View style={[styles.bar, { height: 3 + level, backgroundColor: selected ? c.onGreen : c.green }]} />
                    <Text style={[styles.number, { color: fg }]}>{level}</Text>
                  </Pressable>
                );
              })}
            </View>
          );
        })}
      </View>
      <Text accessibilityLiveRegion="polite" style={[styles.summary, { color: c.inkMuted }]}>
        {value === null ? t('ui.effort.none') : t('ui.effort.selected', { level: value, word: effortWord(value) })}
      </Text>
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: Spacing.two },
  rows: { gap: Spacing.two },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    borderRadius: Radius.md,
    paddingLeft: Spacing.three,
    paddingRight: Spacing.two,
    paddingVertical: Spacing.one,
    minHeight: 64,
  },
  word: { ...Type.bodyMedium, flex: 1 },
  option: {
    width: TouchTarget,
    minHeight: 56,
    borderRadius: Radius.sm,
    alignItems: 'center',
    justifyContent: 'flex-end',
    paddingBottom: Spacing.one,
    gap: Spacing.half,
  },
  bar: { width: 16, borderRadius: Spacing.half },
  number: Type.bodyStrong,
  summary: Type.secondary,
  dimmed: { opacity: 0.7 },
});
