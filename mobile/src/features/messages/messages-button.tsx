import { Ionicons } from '@expo/vector-icons';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Radius, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

type Props = { unreadCount: number; onPress: () => void };

// Entry point to the coach thread, next to the notices bell on Hoy. The badge
// shows the unread count (99+ capped) and the label speaks the exact number.
export function MessagesButton({ unreadCount, onPress }: Props) {
  const c = useColors();
  const label =
    unreadCount > 0 ? t('messages.entryLabelUnread', { count: unreadCount }) : t('messages.entryLabel');

  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      accessibilityLabel={label}
      style={({ pressed }) => [styles.button, { backgroundColor: c.surface }, pressed && styles.dimmed]}
    >
      <Ionicons name="chatbubbles-outline" size={26} color={c.ink} />
      {unreadCount > 0 ? (
        <View style={[styles.badge, { backgroundColor: c.green }]} testID="messages-badge">
          <Text style={[styles.badgeText, { color: c.onGreen }]}>{unreadCount > 99 ? '99+' : unreadCount}</Text>
        </View>
      ) : null}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  button: {
    width: TouchTarget,
    height: TouchTarget,
    borderRadius: Radius.pill,
    alignItems: 'center',
    justifyContent: 'center',
  },
  dimmed: { opacity: 0.7 },
  badge: {
    position: 'absolute',
    top: 2,
    right: 0,
    minWidth: 20,
    height: 20,
    paddingHorizontal: 5,
    borderRadius: Radius.pill,
    alignItems: 'center',
    justifyContent: 'center',
  },
  badgeText: { ...Type.label, fontSize: 12, lineHeight: 16 },
});
