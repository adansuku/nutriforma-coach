import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useAuth } from '@/auth/context';
import { Chip } from '@/components/ui/chip';
import { coachDisplayName } from '@/features/coach/invitation';
import { Spacing, Type } from '@/constants/theme';
import { t, type Key } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

const PLAN_KEYS: Record<string, Key> = {
  free: 'profile.plan.free',
  pro: 'profile.plan.pro',
  elite: 'profile.plan.elite',
};

type Row = {
  icon: keyof typeof Ionicons.glyphMap;
  label: Key;
  onPress: () => void;
  danger?: boolean;
  detail?: string; // secondary text shown before the chevron
};

export default function Profile() {
  const c = useColors();
  const { user, signOut } = useAuth();
  const router = useRouter();

  const doSignOut = async () => {
    await signOut();
    router.replace('/login');
  };

  const groups: { title: Key; rows: Row[] }[] = [
    {
      title: 'profile.groupData',
      rows: [
        { icon: 'person-outline', label: 'profile.edit', onPress: () => router.push('/(app)/edit-profile') },
        { icon: 'flag-outline', label: 'profile.goal', onPress: () => router.push('/(app)/goal') },
        { icon: 'time-outline', label: 'profile.mealTimes', onPress: () => router.push('/(app)/meal-times') },
        { icon: 'notifications-outline', label: 'profile.notifications', onPress: () => router.push('/(app)/notification-preferences') },
      ],
    },
    {
      title: 'profile.groupCoach',
      rows: [
        {
          icon: 'people-outline',
          label: 'profile.coach',
          detail: user?.coach ? coachDisplayName(user.coach.coach_name) : t('profile.coachNone'),
          onPress: () => router.push('/(app)/coach'),
        },
      ],
    },
    {
      title: 'profile.groupHealth',
      rows: [{ icon: 'medkit-outline', label: 'profile.injuries', onPress: () => router.push('/(app)/injuries') }],
    },
    {
      title: 'profile.groupLegal',
      rows: [{ icon: 'document-text-outline', label: 'profile.legal', onPress: () => router.push('/(app)/legal') }],
    },
    {
      title: 'profile.groupAccount',
      rows: [{ icon: 'log-out-outline', label: 'profile.signOut', onPress: doSignOut, danger: true }],
    },
  ];

  return (
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={styles.container}>
      <Text style={[styles.h1, { color: c.ink }]}>{t('profile.title')}</Text>

      <View style={[styles.card, { backgroundColor: c.surface }]}>
        <Text style={[styles.name, { color: c.ink }]}>{user?.name || t('profile.user')}</Text>
        <Text style={[styles.muted, { color: c.inkMuted }]}>{user?.email}</Text>
        {user?.subscription ? (
          <Chip
            label={PLAN_KEYS[user.subscription] ? t(PLAN_KEYS[user.subscription]) : user.subscription}
          />
        ) : null}
      </View>

      {groups.map((group) => (
        <View key={group.title} style={styles.group}>
          <Text style={[styles.groupTitle, { color: c.inkMuted }]}>{t(group.title)}</Text>
          <View style={[styles.rows, { backgroundColor: c.surface }]}>
            {group.rows.map((row, index) => (
              <Pressable
                key={row.label}
                onPress={row.onPress}
                accessibilityRole="button"
                accessibilityLabel={
                  row.detail ? t('profile.rowWithDetail', { label: t(row.label), detail: row.detail }) : t(row.label)
                }
                style={({ pressed }) => [
                  styles.row,
                  index > 0 && { borderTopWidth: 1, borderTopColor: c.border },
                  pressed && styles.dimmed,
                ]}
              >
                <Ionicons name={row.icon} size={22} color={row.danger ? c.danger : c.greenText} />
                <Text style={[styles.rowLabel, { color: row.danger ? c.danger : c.ink }]}>
                  {t(row.label)}
                </Text>
                {row.detail ? (
                  <Text style={[styles.rowDetail, { color: c.inkMuted }]} numberOfLines={1}>
                    {row.detail}
                  </Text>
                ) : null}
                {!row.danger && <Ionicons name="chevron-forward" size={18} color={c.inkMuted} />}
              </Pressable>
            ))}
          </View>
        </View>
      ))}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: { padding: Spacing.three, gap: Spacing.three, paddingBottom: Spacing.five },
  h1: { ...Type.title, paddingTop: Spacing.four },
  card: { borderRadius: 16, padding: Spacing.three, gap: Spacing.half },
  name: Type.subtitle,
  muted: Type.secondary,
  group: { gap: Spacing.one },
  groupTitle: { ...Type.secondaryStrong, textTransform: 'uppercase', letterSpacing: 1 },
  rows: { borderRadius: 16, overflow: 'hidden' },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    minHeight: 56,
    paddingHorizontal: Spacing.three,
  },
  rowLabel: { ...Type.body, flex: 1 },
  rowDetail: { ...Type.secondary, flexShrink: 1, maxWidth: '45%' },
  dimmed: { opacity: 0.85 },
});
