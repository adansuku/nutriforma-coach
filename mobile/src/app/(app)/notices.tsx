import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import * as noticesApi from '@/api/notices';
import { EmptyState } from '@/components/ui/empty-state';
import { ErrorState } from '@/components/ui/error-state';
import { ScreenHeader } from '@/components/ui/screen-header';
import { SkeletonList } from '@/components/ui/skeleton';
import { TextButton } from '@/components/ui/text-button';
import { Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { noticeIcon, noticeRoute, noticeText, relativeDate } from '@/features/notices/notices';
import { useColors } from '@/hooks/use-colors';
import { useResource } from '@/hooks/use-resource';
import { t } from '@/i18n';

export default function Notices() {
  const c = useColors();
  const router = useRouter();
  const resource = useResource(() => noticesApi.listNotices().then((list) => list.notices), [], { onFocus: true });
  const notices = resource.data ?? [];

  const unread = notices.filter((n) => n.read_at === null).length;
  const now = new Date().toISOString();

  // Optimistic: the row reads as read at once; the server call is best effort
  // and the next focus reconciles the state.
  const open = (notice: noticesApi.Notice) => {
    if (notice.read_at === null) {
      resource.setData((list) => (list ?? []).map((n) => (n.id === notice.id ? { ...n, read_at: now } : n)));
      noticesApi.markRead(notice.id).catch(() => undefined);
    }
    const route = noticeRoute(notice);
    if (route) router.push(route);
  };

  const readAll = () => {
    resource.setData((list) => (list ?? []).map((n) => (n.read_at === null ? { ...n, read_at: now } : n)));
    noticesApi.markAllRead().catch(() => undefined);
  };

  // Header outside the scroll (also while loading or on error); the
  // preferences live in its right slot as an icon button (C23, C26).
  const settings = (
    <Pressable
      onPress={() => router.push('/(app)/notification-preferences')}
      accessibilityRole="button"
      accessibilityLabel={t('notices.settings')}
      hitSlop={4}
      style={({ pressed }) => [styles.iconButton, pressed && styles.dimmed]}
    >
      <Ionicons name="settings-outline" size={24} color={c.ink} />
    </Pressable>
  );

  const content = () => {
    if (resource.status === 'loading') return <SkeletonList rows={4} />;
    if (resource.status === 'error') return <ErrorState kind={resource.kind} onRetry={resource.reload} />;
    if (notices.length === 0) {
      return <EmptyState icon="notifications-off-outline" title={t('notices.emptyTitle')} message={t('notices.emptyBody')} />;
    }

    return (
      <>
        {unread > 0 && (
          <View style={styles.actions}>
            <Text style={[styles.date, styles.flex, { color: c.inkMuted }]}>
              {t('notices.unreadCount', { count: unread })}
            </Text>
            <TextButton label={t('notices.markAll')} onPress={readAll} />
          </View>
        )}
        {notices.map((notice) => (
          <NoticeRow key={notice.id} notice={notice} onOpen={() => open(notice)} />
        ))}
      </>
    );
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('notices.title')} fallback="/(app)/plan" right={settings} />
      <ScrollView contentContainerStyle={styles.container}>{content()}</ScrollView>
    </View>
  );
}

// One notice on the surface (C27): unread ones carry a green dot and a bold
// title, never a selected-looking fill. Only rows that lead somewhere get a
// chevron; a read row without a destination is plain text.
function NoticeRow({ notice, onOpen }: { notice: noticesApi.Notice; onOpen: () => void }) {
  const c = useColors();
  const { title, body } = noticeText(notice);
  const date = relativeDate(notice.created_at);
  const isUnread = notice.read_at === null;
  const route = noticeRoute(notice);
  const label = t(isUnread ? 'notices.rowLabelUnread' : 'notices.rowLabel', { title, body, date });

  const content = (
    <>
      <View style={[styles.icon, { backgroundColor: c.background }]}>
        <Ionicons name={noticeIcon(notice.kind)} size={24} color={c.greenText} />
      </View>
      <View style={styles.flex}>
        <View style={styles.titleRow}>
          {isUnread ? <View style={[styles.dot, { backgroundColor: c.green }]} testID="unread-dot" /> : null}
          <Text style={[isUnread ? styles.titleUnread : styles.title, styles.flexText, { color: c.ink }]}>{title}</Text>
        </View>
        <Text style={[styles.body, { color: c.inkMuted }]}>{body}</Text>
        <Text style={[styles.date, { color: c.inkMuted }]}>{date}</Text>
      </View>
      {route ? <Ionicons name="chevron-forward" size={20} color={c.inkMuted} testID="notice-chevron" /> : null}
    </>
  );

  // Without a destination the row only exists to be marked read.
  if (!route && !isUnread) {
    return (
      <View accessible accessibilityLabel={label} style={[styles.row, { backgroundColor: c.surface }]}>
        {content}
      </View>
    );
  }

  return (
    <Pressable
      onPress={onOpen}
      accessibilityRole="button"
      accessibilityLabel={label}
      style={({ pressed }) => [styles.row, { backgroundColor: c.surface }, pressed && styles.dimmed]}
    >
      {content}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.two, gap: Spacing.two, paddingBottom: Spacing.five },
  // One compact row: how many are unread and the action that clears them.
  actions: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two },
  iconButton: { width: TouchTarget, height: TouchTarget, alignItems: 'center', justifyContent: 'center', marginRight: -Spacing.two },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.three,
    padding: Spacing.three,
    borderRadius: Radius.lg,
  },
  icon: { width: 44, height: 44, borderRadius: Radius.pill, alignItems: 'center', justifyContent: 'center' },
  titleRow: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two },
  title: Type.bodyMedium,
  titleUnread: Type.bodyStrong,
  body: Type.body,
  date: Type.secondary,
  flex: { flex: 1, gap: Spacing.half },
  flexText: { flexShrink: 1 },
  dot: { width: Spacing.two + Spacing.half, height: Spacing.two + Spacing.half, borderRadius: Radius.pill },
  dimmed: { opacity: 0.7 },
});
