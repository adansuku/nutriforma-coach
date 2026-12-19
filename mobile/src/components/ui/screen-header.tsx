import { Ionicons } from '@expo/vector-icons';
import { type Href } from 'expo-router';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Spacing, TouchTarget, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useGoBack } from '@/hooks/use-go-back';

type Props = {
  title: string;
  onBack?: () => void;
  /** Where back leads when there is no history (web reload, deep link). */
  fallback?: Href;
  right?: React.ReactNode;
};

// Screen header with a back affordance and the title. The back button keeps
// the documented minimum touch target even though the icon is small.
export function ScreenHeader({ title, onBack, fallback, right }: Props) {
  const c = useColors();
  const defaultBack = useGoBack(fallback);
  const goBack = onBack ?? defaultBack;

  return (
    <View style={styles.wrap}>
      <Pressable
        onPress={goBack}
        accessibilityRole="button"
        accessibilityLabel={t('common.back')}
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
