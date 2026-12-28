import { request } from './client';

export const MESSAGE_MAX_LENGTH = 2000;

export type MessageAnchor = {
  type: 'session' | 'meal';
  id: string;
  /** "YYYY-MM-DD"; null when the backend cannot place it. */
  date: string | null;
  title: string;
};

// Mirrors MessageSerializer (NUTRI-060).
export type Message = {
  id: string;
  conversation_id: string;
  from: 'coach' | 'client';
  mine: boolean;
  sender: { id: string; name: string | null };
  body: string;
  image_url: string | null;
  session_id: string | null;
  meal_id: string | null;
  anchor: MessageAnchor | null;
  /** ISO 8601 with microseconds: it doubles as the polling cursor. */
  created_at: string;
};

// Mirrors ConversationSerializer for the client side.
export type Conversation = {
  id: string | null;
  coach_client_id: string;
  status: 'active' | 'archived';
  read_only: boolean;
  coach: { id: string; name: string | null };
  last_message_at: string | null;
  unread_count: number;
  poll_interval_seconds: number;
};

export type MessageList = {
  messages: Message[];
  unread_count: number;
  read_only: boolean;
  poll_interval_seconds: number;
};

// 404 (ApiError) means the user has no coach link.
export async function getConversation(): Promise<Conversation> {
  return request<Conversation>('/conversation');
}

export async function listMessages(opts: { after?: string; limit?: number } = {}): Promise<MessageList> {
  const params: string[] = [];
  if (opts.after) params.push(`after=${encodeURIComponent(opts.after)}`);
  if (opts.limit) params.push(`limit=${opts.limit}`);
  return request<MessageList>(`/conversation/messages${params.length ? `?${params.join('&')}` : ''}`);
}

export async function sendMessage(body: string): Promise<Message> {
  return request<Message>('/conversation/messages', { method: 'POST', body: { body } });
}

export async function markConversationRead(): Promise<{ unread_count: number; read_at: string }> {
  return request('/conversation/read', { method: 'PUT' });
}
