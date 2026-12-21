import { Ionicons } from '@expo/vector-icons';
import { StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

/** Marks a session or meal written by the athlete's coach (NUTRI-054). */
export function CoachTag() {
  const c = useColors();

  return (
    <View style={[styles.tag, { backgroundColor: c.greenSoft }]}>
      <Ionicons name="person-circle-outline" size={18} color={c.greenText} />
      <Text style={[styles.label, { color: c.greenText }]}>{t('plan.fromCoach')}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  tag: {
    flexDirection: 'row',
    alignItems: 'center',
    alignSelf: 'flex-start',
    gap: Spacing.one,
    borderRadius: Radius.pill,
    paddingVertical: Spacing.one,
    paddingHorizontal: Spacing.two,
  },
  // 15 px: `Type.label` (14) is for the tab bar only (T6).
  label: Type.secondaryStrong,
});
