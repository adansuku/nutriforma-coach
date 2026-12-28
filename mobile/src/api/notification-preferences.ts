import { request } from './client';

// Push is listed by the API but not usable yet (NUTRI-038).
export type NotificationChannel = 'in_app' | 'email' | 'push';

export type NotificationPreference = {
  kind: string;
  channels: Record<NotificationChannel, boolean>;
};

export type NotificationPreferenceList = { preferences: NotificationPreference[] };

export type NotificationPreferenceUpdate = {
  kind: string;
  channel: NotificationChannel;
  enabled: boolean;
};

export async function getNotificationPreferences(): Promise<NotificationPreferenceList> {
  return request<NotificationPreferenceList>('/notification_preferences');
}

export async function updateNotificationPreferences(
  preferences: NotificationPreferenceUpdate[],
): Promise<NotificationPreferenceList> {
  return request<NotificationPreferenceList>('/notification_preferences', {
    method: 'PUT',
    body: { preferences },
  });
}
