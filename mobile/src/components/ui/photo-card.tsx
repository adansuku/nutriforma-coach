import { Image } from 'expo-image';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useReducedMotion } from 'react-native-reanimated';
import { Chip } from '@/components/ui/chip';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = {
  imageUrl: string | null;
  title: string;
  chipLabel?: string;
  onPress?: () => void;
  height?: number;
};

// Catalog card: photo with a dark veil so the title stays readable on top,
// plus an optional chip (microbiota tag, draft state...).
export function PhotoCard({ imageUrl, title, chipLabel, onPress, height = 180 }: Props) {
  const c = useColors();
  const reduceMotion = useReducedMotion();

  const body = (
    <View style={[styles.frame, { height, backgroundColor: c.surface }]}>
      {imageUrl ? (
        <Image
          source={{ uri: imageUrl }}
          style={StyleSheet.absoluteFill}
          contentFit="cover"
          transition={reduceMotion ? 0 : 150}
          accessibilityIgnoresInvertColors
        />
      ) : (
        <View style={[StyleSheet.absoluteFill, { backgroundColor: c.surface }]} />
      )}
      <View style={[StyleSheet.absoluteFill, { backgroundColor: c.overlay }]} />
      {chipLabel ? (
        <View style={styles.chip}>
          <Chip label={chipLabel} />
        </View>
      ) : null}
      <Text style={[styles.title, { color: c.background }]} numberOfLines={2}>
        {title}
      </Text>
    </View>
  );

  if (!onPress) {
    return <View style={[styles.card, { backgroundColor: c.surface }]}>{body}</View>;
  }

  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      accessibilityLabel={chipLabel ? `${title}. ${chipLabel}` : title}
      style={({ pressed }) => [styles.card, { backgroundColor: c.surface }, pressed && styles.dimmed]}
    >
      {body}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  card: { borderRadius: Radius.lg, overflow: 'hidden' },
  frame: { justifyContent: 'flex-end', padding: Spacing.three },
  chip: { position: 'absolute', top: Spacing.three, left: Spacing.three },
  title: Type.subtitle,
  dimmed: { opacity: 0.9 },
});
