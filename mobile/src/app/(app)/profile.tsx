import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import { useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { getProfile } from '@/api/profile';
import { listSports } from '@/api/sports';
import { useAuth } from '@/auth/context';
import { ConfirmBlock } from '@/components/ui/confirm-block';
import { ScreenHeader } from '@/components/ui/screen-header';
import { SettingRow, SettingsSection } from '@/components/ui/settings-section';
import { Skeleton, SkeletonBlock } from '@/components/ui/skeleton';
import { Tag } from '@/components/ui/tag';
import { TextButton } from '@/components/ui/text-button';
import { coachDisplayName } from '@/features/coach/invitation';
import { Radius, Spacing, Type } from '@/constants/theme';
import { t, type Key } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useResource } from '@/hooks/use-resource';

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
  detail?: string; // secondary text under the label
  expanded?: boolean; // opens a confirmation in place
};

// Name of the athlete's sport from the catalogue; null without a profile or
// sport. A sport the catalogue no longer lists shows its stored key.
async function loadSportName(): Promise<string | null> {
  const [profile, sports] = await Promise.all([getProfile(), listSports()]);
  const key = profile?.sport ?? null;
  if (!key) return null;
  return sports.find((sport) => sport.key === key)?.name ?? key;
}

export default function Profile() {
  const c = useColors();
  const { user, signOut } = useAuth();
  const router = useRouter();
  // Only the sport comes from the API (A37); the rows never wait for it.
  const sport = useResource(loadSportName, [], { onFocus: true });

  // «Cerrar sesión» asks first, in place (A35). Signing out always ends the
  // session on the device (`signOut` clears it even when the server call
  // fails), so a rejected logout still goes to login instead of throwing.
  const [confirmingSignOut, setConfirmingSignOut] = useState(false);
  const [signingOut, setSigningOut] = useState(false);

  const doSignOut = async () => {
    if (signingOut) return;
    setSigningOut(true);
    try {
      await signOut();
    } catch {
      // Already signed out locally; the server forgets the token on its own.
    }
    router.replace('/login');
  };

  const coach = user?.coach ?? null;
  const messagesRow: Row = {
    icon: 'chatbubbles-outline',
    label: 'profile.messages',
    onPress: () => router.push('/(app)/messages'),
  };

  // Four groups (A6, A32): the plan settings, the coach and its thread, the
  // notices and privacy, and the account.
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
      rows: [
        {
          icon: 'log-out-outline',
          label: 'profile.signOut',
          onPress: () => setConfirmingSignOut(true),
          danger: true,
          expanded: confirmingSignOut,
        },
      ],
    },
  ];

  const plan = user?.subscription
    ? PLAN_KEYS[user.subscription] ? t(PLAN_KEYS[user.subscription]) : user.subscription
    : null;

  const sportTag = () => {
    if (sport.status === 'loading') {
      return (
        <Skeleton>
          <SkeletonBlock width={96} height={Type.secondaryStrong.lineHeight + Spacing.one} radius={Radius.pill} />
        </Skeleton>
      );
    }
    if (sport.status === 'error') {
      return (
        <View style={styles.sportError}>
          <Text style={[styles.muted, { color: c.inkMuted }]}>{t('profile.sportLoadError')}</Text>
          <TextButton label={t('common.retry')} onPress={sport.reload} />
        </View>
      );
    }
    return sport.data ? <Tag label={sport.data} tone="green" /> : null;
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      {/* Root tab: the common header without «back», outside the scroll. */}
      <ScreenHeader title={t('profile.title')} showBack={false} />
      <ScrollView contentContainerStyle={styles.container}>
        <View style={[styles.card, { backgroundColor: c.surface }]}>
          <Text style={[styles.name, { color: c.ink }]}>{user?.name || t('profile.user')}</Text>
          <Text style={[styles.muted, { color: c.inkMuted }]}>{user?.email}</Text>
          <View style={styles.tags}>
            {sportTag()}
            {plan ? <Tag label={t('profile.planTag', { plan })} /> : null}
          </View>
        </View>

        {groups.map((group) => (
          <SettingsSection key={group.title} title={t(group.title)}>
            {group.rows.map((row) => (
              <SettingRow
                key={row.label}
                icon={row.icon}
                label={t(row.label)}
                detail={row.detail}
                onPress={row.onPress}
                variant={row.danger ? 'danger' : 'default'}
                // Signing out goes nowhere: no chevron.
                trailing={row.danger ? <View /> : undefined}
                accessibilityState={row.expanded === undefined ? undefined : { expanded: row.expanded }}
                disabled={row.danger && signingOut}
              />
            ))}
          </SettingsSection>
        ))}

        {confirmingSignOut ? (
          <ConfirmBlock
            title={t('profile.signOutTitle')}
            message={t('profile.signOutBody')}
            confirmLabel={t('profile.signOutConfirm')}
            onConfirm={doSignOut}
            onCancel={() => setConfirmingSignOut(false)}
            busy={signingOut}
          />
        ) : null}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.two, gap: Spacing.four, paddingBottom: Spacing.five },
  card: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.one },
  name: Type.subtitle,
  muted: Type.secondary,
  tags: { flexDirection: 'row', flexWrap: 'wrap', alignItems: 'center', gap: Spacing.two, marginTop: Spacing.two },
  sportError: { flexDirection: 'row', flexWrap: 'wrap', alignItems: 'center', gap: Spacing.one },
});
