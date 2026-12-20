import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useAuth } from '@/auth/context';
import { Chip } from '@/components/ui/chip';
import { ScreenHeader } from '@/components/ui/screen-header';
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

  const coach = user?.coach ?? null;
  const messagesRow: Row = {
    icon: 'chatbubbles-outline',
    label: 'profile.messages',
    onPress: () => router.push('/(app)/messages'),
  };

  // Four groups (A6, A32): the plan settings, the coach and its thread, the
  // notices and privacy, and the account. No counters here: Perfil does not
  // call the API (the badges live in the Hoy header).
  const groups: { title: Key; rows: Row[] }[] = [
    {
      title: 'profile.groupPlan',
      rows: [
        { icon: 'person-outline', label: 'profile.data', onPress: () => router.push('/(app)/edit-profile') },
        { icon: 'flag-outline', label: 'profile.goal', onPress: () => router.push('/(app)/goal') },
        { icon: 'medkit-outline', label: 'profile.injuries', onPress: () => router.push('/(app)/injuries') },
        { icon: 'time-outline', label: 'profile.mealTimes', onPress: () => router.push('/(app)/meal-times') },
      ],
    },
    {
      title: 'profile.groupCoach',
      rows: [
        {
          icon: 'people-outline',
          label: 'profile.coach',
          detail: coach ? coachDisplayName(coach.coach_name) : t('profile.coachNone'),
          onPress: () => router.push('/(app)/coach'),
        },
        // Without a coach there is nobody to write to.
        ...(coach ? [messagesRow] : []),
      ],
    },
    {
      title: 'profile.groupNotices',
      rows: [
        { icon: 'notifications-outline', label: 'profile.notices', onPress: () => router.push('/(app)/notices') },
        {
          icon: 'options-outline',
          label: 'profile.notificationPrefs',
          onPress: () => router.push('/(app)/notification-preferences'),
        },
        { icon: 'document-text-outline', label: 'profile.legal', onPress: () => router.push('/(app)/legal') },
        { icon: 'shield-checkmark-outline', label: 'profile.privacy', onPress: () => router.push('/(app)/privacy') },
      ],
    },
    {
      title: 'profile.groupAccount',
      rows: [{ icon: 'log-out-outline', label: 'profile.signOut', onPress: doSignOut, danger: true }],
    },
  ];

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      {/* Root tab: the common header without «back», outside the scroll. */}
      <ScreenHeader title={t('profile.title')} showBack={false} />
      <ScrollView contentContainerStyle={styles.container}>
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
            <Text style={[styles.groupTitle, { color: c.inkMuted }]} accessibilityRole="header">
              {t(group.title)}
            </Text>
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
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: { padding: Spacing.three, gap: Spacing.three, paddingBottom: Spacing.five },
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
