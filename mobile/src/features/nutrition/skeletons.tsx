import { StyleSheet, View } from 'react-native';
import { Skeleton, SkeletonBlock } from '@/components/ui/skeleton';
import { Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { RECIPE_PHOTO_HEIGHT } from './recipe-tags';

const RING = 120;

/** Comidas while the plan loads: day pills, kcal ring, macro bars and two meals. */
export function NutritionSkeleton() {
  return (
    <Skeleton style={styles.stack}>
      <View style={styles.days}>
        {Array.from({ length: 7 }, (_, index) => (
          <View key={index} style={styles.day}>
            <SkeletonBlock height={TouchTarget + Spacing.four} radius={Radius.md} onBackground />
          </View>
        ))}
      </View>
      <View style={styles.center}>
        <SkeletonBlock width={RING} height={RING} radius={Radius.pill} onBackground />
      </View>
      {Array.from({ length: 3 }, (_, index) => (
        <View key={index} style={styles.bar}>
          <SkeletonBlock width="55%" height={Type.secondary.lineHeight} onBackground />
          <SkeletonBlock height={Spacing.two} radius={Radius.pill} onBackground />
        </View>
      ))}
      {Array.from({ length: 2 }, (_, index) => (
        <View key={index} style={styles.bar}>
          <SkeletonBlock height={RECIPE_PHOTO_HEIGHT} radius={Radius.lg} onBackground />
          <SkeletonBlock width="60%" height={Type.secondary.lineHeight} onBackground />
        </View>
      ))}
    </Skeleton>
  );
}

/** Recipe detail while it loads: photo, tags, macros and the ingredient list. */
export function RecipeSkeleton() {
  return (
    <Skeleton style={styles.stack}>
      <SkeletonBlock height={RECIPE_PHOTO_HEIGHT} radius={Radius.lg} onBackground />
      <View style={styles.tags}>
        <SkeletonBlock width={88} height={Type.secondary.lineHeight + Spacing.one} radius={Radius.pill} onBackground />
        <SkeletonBlock width={112} height={Type.secondary.lineHeight + Spacing.one} radius={Radius.pill} onBackground />
      </View>
      {Array.from({ length: 4 }, (_, index) => (
        <SkeletonBlock key={index} height={Type.secondary.lineHeight} onBackground />
      ))}
      <SkeletonBlock width="45%" height={Type.subtitle.lineHeight} onBackground />
      {Array.from({ length: 3 }, (_, index) => (
        <SkeletonBlock key={index} width={index === 2 ? '70%' : '100%'} onBackground />
      ))}
    </Skeleton>
  );
}

const styles = StyleSheet.create({
  stack: { gap: Spacing.three },
  days: { flexDirection: 'row', gap: Spacing.one },
  day: { flex: 1 },
  center: { alignItems: 'center' },
  bar: { gap: Spacing.two },
  tags: { flexDirection: 'row', gap: Spacing.one },
});
