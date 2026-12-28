import { StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = {
  label: string;
  tone?: 'neutral' | 'green';
};

// Static label (sport, meal type, "Tu entrenador"): never pressable, never
// looks selected. The neutral tone is filled with the background plus a track
// border, so it reads on a surface card and on the page alike. For a pressable
// choice use Chip.
export function Tag({ label, tone = 'neutral' }: Props) {
  const c = useColors();
  const palette =
    tone === 'green'
      ? { background: c.greenSoft, border: c.greenSoft, text: c.greenText }
      : { background: c.background, border: c.track, text: c.ink };

  return (
    <View style={[styles.tag, { backgroundColor: palette.background, borderColor: palette.border }]}>
      <Text style={[styles.label, { color: palette.text }]}>{label}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  tag: {
    alignSelf: 'flex-start',
    borderWidth: 1,
    borderRadius: Radius.pill,
    paddingHorizontal: Spacing.two + Spacing.one,
    paddingVertical: Spacing.half,
  },
  label: Type.secondaryStrong,
});
