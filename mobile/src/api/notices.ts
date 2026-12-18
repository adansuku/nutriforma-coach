import { request } from './client';

export type NoticeKind =
  | 'plan_generated'
  | 'plan_adjusted_injury'
  | 'checkin_processed'
  | 'checkin_in_review'
  | 'checkin_reviewed'
  | 'checkin_pending'
  | 'plan_assigned'
  | 'plan_updated'
  | 'coach_comment'
  | 'message_new';

// The backend stores kind + payload only; the texts live in the i18n
// dictionary (NUTRI-029). `kind` may be a value this build does not know yet.
export type Notice = {
  id: string;
  kind: NoticeKind | (string & {});
  payload: Record<string, unknown>;
  read_at: string | null;
  created_at: string;
};

export type NoticeList = { unread_count: number; notices: Notice[] };

export async function listNotices(): Promise<NoticeList> {
  return request<NoticeList>('/notices');
}

export async function markRead(id: string): Promise<void> {
  await request<unknown>(`/notices/${id}/read`, { method: 'PUT' });
}

export async function markAllRead(): Promise<void> {
  await request<unknown>('/notices/read_all', { method: 'PUT' });
}
