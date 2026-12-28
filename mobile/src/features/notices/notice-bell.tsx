import { IconButton } from '@/components/ui/icon-button';
import { t } from '@/i18n';

type Props = { unreadCount: number; onPress: () => void };

// Notices entry for the Hoy header (B9): bell with its visible label and a
// badge with the unread count (99+ capped); the spoken label says the exact
// count. Static, so nothing to tone down for reduced motion.
export function NoticeBell({ unreadCount, onPress }: Props) {
  return (
    <IconButton
      icon="notifications-outline"
      label={t('hoy.noticesShort')}
      showLabel
      count={unreadCount}
      onPress={onPress}
      accessibilityLabel={
        unreadCount > 0 ? t('notices.bellLabelUnread', { count: unreadCount }) : t('notices.bellLabel')
      }
      badgeTestID="notice-badge"
    />
  );
}
