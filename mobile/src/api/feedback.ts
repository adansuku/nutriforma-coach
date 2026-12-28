import { request } from './client';
import type { SessionFeedback } from './plans';

// Session feedback (NUTRI-054). PUT replaces rpe and comment (absent = null);
// DELETE takes the session back to pending. Both answer with the resulting state.

export type SessionFeedbackState = {
  session_id: string;
  completed: boolean;
  completed_at: string | null;
  skipped: boolean;
  feedback: SessionFeedback | null;
};

export async function saveSessionFeedback(
  sessionId: string,
  input: { status: 'done' | 'skipped'; rpe?: number | null; comment?: string | null },
): Promise<SessionFeedbackState> {
  return request<SessionFeedbackState>(`/sessions/${sessionId}/feedback`, { method: 'PUT', body: input });
}

export async function deleteSessionFeedback(sessionId: string): Promise<SessionFeedbackState> {
  return request<SessionFeedbackState>(`/sessions/${sessionId}/feedback`, { method: 'DELETE' });
}
