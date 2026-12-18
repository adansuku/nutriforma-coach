import { StyleSheet, Text, View } from 'react-native';
import { Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = { steps: string[] };

// Numbered method in large text, readable at arm's length while cooking or
// training. Each step is one accessible element ("1. Hervir el agua").
export function StepsList({ steps }: Props) {
  const c = useColors();

  return (
    <View style={styles.list}>
      {steps.map((step, index) => (
        <View key={`${index}-${step}`} style={styles.step} accessible accessibilityLabel={`${index + 1}. ${step}`}>
          <Text style={[styles.number, { color: c.greenText }]}>{index + 1}</Text>
          <Text style={[styles.text, { color: c.ink }]}>{step}</Text>
        </View>
      ))}
    </View>
  );
}

const styles = StyleSheet.create({
  list: { gap: Spacing.three },
  step: { flexDirection: 'row', gap: Spacing.two, alignItems: 'flex-start' },
  number: { ...Type.subtitle, minWidth: 32 },
  text: { ...Type.body, fontSize: 20, lineHeight: 28, flex: 1 },
});
