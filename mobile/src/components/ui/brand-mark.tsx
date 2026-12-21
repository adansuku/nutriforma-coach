import { StyleSheet, Text, View } from 'react-native';
import { Brand, Radius, Type } from '@/constants/theme';

type Props = {
  /** Side in px; 56 on access screens, 72+ switches to the title type. */
  size?: number;
  /** Give it a name only when it stands alone (no "Nutriforma" text next to it). */
  accessibilityLabel?: string;
};

// The single app mark: the "N" monogram on the action green (welcome, access,
// invitation). Decorative by default.
export function BrandMark({ size = 56, accessibilityLabel }: Props) {
  const text = size >= 72 ? Type.title : Type.subtitle;
  return (
    <View
      accessible={Boolean(accessibilityLabel)}
      accessibilityRole={accessibilityLabel ? 'image' : undefined}
      accessibilityLabel={accessibilityLabel}
      importantForAccessibility={accessibilityLabel ? 'yes' : 'no-hide-descendants'}
      accessibilityElementsHidden={!accessibilityLabel}
      style={[styles.mark, { width: size, height: size, borderRadius: size >= 48 ? Radius.lg : Radius.sm }]}
    >
      <Text style={[text, styles.text]}>N</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  mark: { backgroundColor: Brand.green, alignItems: 'center', justifyContent: 'center' },
  text: { color: Brand.onGreen },
});
