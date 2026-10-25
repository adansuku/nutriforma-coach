import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = {
  title: string;
  onBack?: () => void;
  right?: React.ReactNode;
};

// Screen header with a back affordance and the title. The back button keeps
// the documented minimum touch target even though the icon is small.
export function ScreenHeader({ title, onBack, right }: Props) {
  const router = useRouter();
  const c = useColors();
  const goBack = onBack ?? (() => router.back());

  return (
    <View style={styles.wrap}>
      <Pressable
        onPress={goBack}
        accessibilityRole="button"
        accessibilityLabel="Atrás"
        hitSlop={8}
        style={({ pressed }) => [styles.back, pressed && styles.dimmed]}
      >
        <Ionicons name="chevron-back" size={24} color={c.ink} />
      </Pressable>
      <Text style={[styles.title, { color: c.ink }]} numberOfLines={1} accessibilityRole="header">
        {title}
      </Text>
      <View style={styles.right}>{right}</View>
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    paddingVertical: Spacing.two,
  },
  back: {
    width: TouchTarget,
    height: TouchTarget,
    alignItems: 'center',
    justifyContent: 'center',
    marginLeft: -Spacing.two,
  },
  title: { ...Type.title, flex: 1 },
  right: { minWidth: TouchTarget, alignItems: 'flex-end' },
  dimmed: { opacity: 0.7 },
});
