import { Ionicons } from '@expo/vector-icons';
import { Image } from 'expo-image';
import { useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useReducedMotion } from 'react-native-reanimated';
import { Chip } from '@/components/ui/chip';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

/** Shared proportion of recipe and exercise photos (B14) when no `height` is given. */
export const PHOTO_ASPECT = 4 / 3;

export type PhotoKind = 'recipe' | 'exercise' | 'session';

const PLACEHOLDER_ICONS: Record<PhotoKind, keyof typeof Ionicons.glyphMap> = {
  recipe: 'restaurant-outline',
  exercise: 'barbell-outline',
  session: 'fitness-outline',
};

type Props = {
  imageUrl: string | null;
  title: string;
  chipLabel?: string;
  onPress?: () => void;
  /**
   * Minimum height of a banner card. Without it the card keeps `PHOTO_ASPECT`
   * (width : height), the proportion every recipe/exercise photo shares.
   */
  height?: number;
  /** What the photo shows; picks the icon of the no-photo placeholder. */
  kind?: PhotoKind;
  /** Narrow cards (carousels): body-size title over up to three lines. */
  compact?: boolean;
};

// Catalog card: photo with a dark veil so the title stays readable on top,
// plus an optional chip (microbiota tag, meal slot...). Without a photo, a
// soft green fill with a small icon in the corner stands in: the title keeps
// its place at the bottom and nothing sits on top of it (B14). Chip and title
// flow in a column, so large text grows the card instead of overlapping.
export function PhotoCard({ imageUrl, title, chipLabel, onPress, height, kind, compact }: Props) {
  const c = useColors();
  const reduceMotion = useReducedMotion();
  // Track which URL failed instead of a boolean: FlatList recycles cards and a
  // new URL deserves a new attempt without an effect.
  const [failedUrl, setFailedUrl] = useState<string | null>(null);
  const showPhoto = Boolean(imageUrl) && failedUrl !== imageUrl;
  const size = height === undefined ? { aspectRatio: PHOTO_ASPECT } : { minHeight: height };

  const body = (
    <View style={[styles.frame, size, { backgroundColor: showPhoto ? c.surface : c.greenSoft }]}>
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
      ) : null}
      <View style={styles.top}>
        {chipLabel ? <Chip label={chipLabel} /> : <View />}
        {showPhoto ? null : (
          <View
            testID="photo-placeholder"
            accessibilityElementsHidden
            importantForAccessibility="no-hide-descendants"
          >
            <Ionicons name={kind ? PLACEHOLDER_ICONS[kind] : 'image-outline'} size={28} color={c.greenText} />
          </View>
        )}
      </View>
      <Text
        style={[compact ? styles.titleCompact : styles.title, { color: showPhoto ? c.background : c.ink }]}
        numberOfLines={compact ? 3 : 2}
      >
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
  frame: { justifyContent: 'space-between', gap: Spacing.two, padding: Spacing.three },
  top: { flexDirection: 'row', alignItems: 'flex-start', justifyContent: 'space-between', gap: Spacing.two },
  title: Type.subtitle,
  titleCompact: Type.bodyStrong,
  dimmed: { opacity: 0.9 },
});
