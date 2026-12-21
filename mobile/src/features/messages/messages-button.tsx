import { IconButton } from '@/components/ui/icon-button';
import { t } from '@/i18n';

type Props = { unreadCount: number; onPress: () => void };

// Entry point to the coach thread, next to the notices button on Hoy (B9):
// icon with its visible label and a badge with the unread count (99+ capped);
// the spoken label carries the exact number.
export function MessagesButton({ unreadCount, onPress }: Props) {
  return (
    <IconButton
      icon="chatbubbles-outline"
      label={t('hoy.messagesShort')}
      showLabel
      count={unreadCount}
      onPress={onPress}
      accessibilityLabel={
        unreadCount > 0 ? t('messages.entryLabelUnread', { count: unreadCount }) : t('messages.entryLabel')
      }
      badgeTestID="messages-badge"
    />
  );
}
