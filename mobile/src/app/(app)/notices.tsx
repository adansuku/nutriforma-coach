import { Ionicons } from '@expo/vector-icons';
import { useFocusEffect, useRouter } from 'expo-router';
import { useCallback, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import * as noticesApi from '@/api/notices';
import { Button } from '@/components/ui/button';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { TextButton } from '@/components/ui/text-button';
import { Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { noticeIcon, noticeRoute, noticeText, relativeDate } from '@/features/notices/notices';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

export default function Notices() {
  const c = useColors();
  const router = useRouter();
  const [notices, setNotices] = useState<noticesApi.Notice[]>([]);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState(false);

  const load = useCallback(async () => {
    try {
      const list = await noticesApi.listNotices();
      setNotices(list.notices);
      setLoadError(false);
    } catch {
      setLoadError(true);
    } finally {
      setLoading(false);
    }
  }, []);

  useFocusEffect(useCallback(() => { load(); }, [load]));

  const unread = notices.filter((n) => n.read_at === null).length;
  const now = new Date().toISOString();

  // Optimistic: the row reads as read at once; the server call is best effort
  // and the next focus reconciles the state.
  const open = (notice: noticesApi.Notice) => {
    if (notice.read_at === null) {
      setNotices((list) => list.map((n) => (n.id === notice.id ? { ...n, read_at: now } : n)));
      noticesApi.markRead(notice.id).catch(() => undefined);
    }
    const route = noticeRoute(notice);
    if (route) router.push(route);
  };

  const readAll = () => {
    setNotices((list) => list.map((n) => (n.read_at === null ? { ...n, read_at: now } : n)));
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

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('notices.title')} fallback="/(app)/plan" right={settings} />
      <ScrollView contentContainerStyle={styles.container}>
        {loading ? (
          <ActivityIndicator color={c.green} style={styles.loader} />
        ) : loadError && notices.length === 0 ? (
          <View style={styles.empty}>
            <Text style={[styles.body, { color: c.inkMuted }]} accessibilityRole="alert">
              {t('notices.loadError')}
            </Text>
            <Button label={t('notices.retry')} variant="tertiary" onPress={load} fullWidth />
          </View>
        ) : notices.length === 0 ? (
          <Reveal style={styles.empty}>
            <Ionicons name="notifications-off-outline" size={40} color={c.inkMuted} />
            <Text style={[styles.emptyTitle, { color: c.ink }]}>{t('notices.emptyTitle')}</Text>
            <Text style={[styles.body, styles.center, { color: c.inkMuted }]}>{t('notices.emptyBody')}</Text>
          </Reveal>
        ) : (
          <>
            {unread > 0 && (
              <View style={styles.actions}>
                <Text style={[styles.date, styles.flex, { color: c.inkMuted }]}>
                  {t('notices.unreadCount', { count: unread })}
                </Text>
                <TextButton label={t('notices.markAll')} onPress={readAll} />
              </View>
            )}
            {notices.map((notice) => {
              const { title, body } = noticeText(notice);
              const date = relativeDate(notice.created_at);
              const isUnread = notice.read_at === null;

              return (
                <Pressable
                  key={notice.id}
                  onPress={() => open(notice)}
                  accessibilityRole="button"
                  accessibilityLabel={t(isUnread ? 'notices.rowLabelUnread' : 'notices.rowLabel', { title, body, date })}
                  style={({ pressed }) => [
                    styles.row,
                    { backgroundColor: isUnread ? c.greenSoft : c.surface },
                    pressed && styles.dimmed,
                  ]}
                >
                  <View style={[styles.icon, { backgroundColor: c.background }]}>
                    <Ionicons name={noticeIcon(notice.kind)} size={24} color={c.greenText} />
                  </View>
                  <View style={styles.flex}>
                    <Text style={[styles.rowTitle, { color: c.ink }]}>{title}</Text>
                    <Text style={[styles.body, { color: c.inkMuted }]}>{body}</Text>
                    <Text style={[styles.date, { color: c.inkMuted }]}>{date}</Text>
                  </View>
                  {isUnread ? <View style={[styles.dot, { backgroundColor: c.green }]} testID="unread-dot" /> : null}
                </Pressable>
              );
            })}
          </>
        )}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: { padding: Spacing.three, gap: Spacing.two, paddingBottom: Spacing.five },
  loader: { marginTop: Spacing.five },
  // One compact row: how many are unread and the action that clears them.
  actions: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two },
  iconButton: { width: TouchTarget, height: TouchTarget, alignItems: 'center', justifyContent: 'center', marginRight: -Spacing.two },
  empty: { alignItems: 'center', gap: Spacing.two, paddingVertical: Spacing.five },
  emptyTitle: Type.subtitle,
  center: { textAlign: 'center' },
  row: {
    flexDirection: 'row',
    alignItems: 'flex-start',
    gap: Spacing.three,
    padding: Spacing.three,
    borderRadius: Radius.lg,
  },
  icon: { width: 44, height: 44, borderRadius: Radius.pill, alignItems: 'center', justifyContent: 'center' },
  rowTitle: Type.bodyStrong,
  body: Type.body,
  date: Type.secondary,
  flex: { flex: 1, gap: 2 },
  dot: { width: 10, height: 10, borderRadius: Radius.pill, marginTop: 6 },
  dimmed: { opacity: 0.7 },
});
