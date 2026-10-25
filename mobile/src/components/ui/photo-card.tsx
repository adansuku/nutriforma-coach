import { Image } from 'expo-image';
import { useState } from 'react';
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
  // Track which URL failed instead of a boolean: FlatList recycles cards and a
  // new URL deserves a new attempt without an effect.
  const [failedUrl, setFailedUrl] = useState<string | null>(null);
  const showPhoto = Boolean(imageUrl) && failedUrl !== imageUrl;

  const body = (
    <View style={[styles.frame, { height, backgroundColor: c.surface }]}>
      {showPhoto ? (
        <>
          <Image
            source={{ uri: imageUrl ?? undefined }}
            style={StyleSheet.absoluteFill}
            contentFit="cover"
            transition={reduceMotion ? 0 : 150}
            accessibilityIgnoresInvertColors
            testID="photo"
            onError={() => setFailedUrl(imageUrl)}
          />
          <View style={[StyleSheet.absoluteFill, { backgroundColor: c.overlay }]} />
        </>
      ) : (
        <View
          style={[StyleSheet.absoluteFill, styles.placeholder, { backgroundColor: c.surface }]}
          accessibilityElementsHidden
          importantForAccessibility="no-hide-descendants"
        >
          <Text style={[styles.monogram, { fontSize: Math.round(height * 0.25), color: c.green }]}>N</Text>
        </View>
      )}
      {chipLabel ? (
        <View style={styles.chip}>
          <Chip label={chipLabel} />
        </View>
      ) : null}
      <Text style={[styles.title, { color: showPhoto ? c.background : c.ink }]} numberOfLines={2}>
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
  placeholder: { alignItems: 'center', justifyContent: 'center' },
  monogram: Type.title,
  title: Type.subtitle,
  dimmed: { opacity: 0.9 },
});
