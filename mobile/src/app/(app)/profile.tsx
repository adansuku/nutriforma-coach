import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useAuth } from '@/auth/context';
import { Chip } from '@/components/ui/chip';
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
      rows: [{ icon: 'person-outline', label: 'profile.edit', onPress: () => router.push('/(app)/edit-profile') }],
    },
    {
      title: 'profile.groupHealth',
      rows: [{ icon: 'medkit-outline', label: 'profile.injuries', onPress: () => router.push('/(app)/injuries') }],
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
  dimmed: { opacity: 0.85 },
});
