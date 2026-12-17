import { request } from './client';

// Coach home (NUTRI-050): GET /organizations/:org/dashboard. Only links in the
// caller's reach (`view_clients`). Lists are newest first, max 20 each.

export type PendingCheckin = {
  coach_client_id: string;
  client_name: string | null;
  checkin_id: string;
  date: string;
  week: number | null;
  adherence: number | null;
  energy: number | null;
};

export type SkippedSession = {
  coach_client_id: string;
  client_name: string | null;
  session_id: string;
  date: string;
  name: string | null;
  type: string;
};

export type DashboardAlertKind = 'no_checkin' | 'injury' | 'invitation_expired';

export type DashboardAlert = {
  kind: DashboardAlertKind;
  coach_client_id: string;
  client_name: string | null;
  date: string;
  // injury → injury area key; invitation_expired → invitation email; else null.
  detail: string | null;
};

export type Dashboard = {
  organization_id: string;
  counts: { active_clients: number; invited_clients: number };
  pending_checkins: PendingCheckin[];
  skipped_sessions: SkippedSession[];
  alerts: DashboardAlert[];
};

export async function getDashboard(organizationId: string): Promise<Dashboard> {
  return request<Dashboard>(`/organizations/${encodeURIComponent(organizationId)}/dashboard`);
}
