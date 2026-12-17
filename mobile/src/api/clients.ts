import type { Checkin } from './checkins';
import { request } from './client';
import type { Goal } from './goals';
import type { Injury } from './injuries';
import type { ProgressSeries } from './measurements';
import type { Person } from './organizations';
import type { Profile } from './profile';

// Coach side of the coach <-> client link (NUTRI-044, docs/03-api §10.1) and
// the client file overview (NUTRI-050). Mirrors CoachClientSerializer.call.

export type ClientStatus = 'invited' | 'active' | 'archived';

/** One `coach_clients` row: the link is also the invitation while `invited`. */
export type CoachClient = {
  id: string;
  organization_id: string;
  status: ClientStatus;
  coach: Person;
  client: Person | null; // null while invited
  email: string | null; // invitation email; null for code-only invitations
  code: string | null; // only while invited
  invite_url: string | null; // only while invited
  expires_at: string | null; // only while invited
  expired: boolean;
  engine_plans: boolean;
  assistant_ids: string[];
  accepted_at: string | null;
  archived_at: string | null;
  created_at: string;
};

export type PlanSummary = {
  id: string;
  origin: string;
  starts_on: string;
  ends_on: string;
};

/** GET /organizations/:org/clients/:id/overview (NUTRI-050). */
export type ClientOverview = {
  client: CoachClient;
  profile: Profile | null; // null while invited or without a profile
  goals: Goal[]; // active goals only
  injuries: Injury[];
  checkins: Checkin[]; // last 8, newest first
  progress: ProgressSeries; // last 12 weeks
  plans: {
    training: PlanSummary | null;
    nutrition: (PlanSummary & { target_kcal: number | null }) | null;
  };
};

const clientsPath = (organizationId: string) =>
  `/organizations/${encodeURIComponent(organizationId)}/clients`;

/** Clients in my reach, newest first. Without `statuses` the backend returns invited + active. */
export async function listClients(organizationId: string, statuses?: ClientStatus[]): Promise<CoachClient[]> {
  const qs = statuses && statuses.length > 0 ? `?status=${statuses.join(',')}` : '';
  return request<CoachClient[]>(`${clientsPath(organizationId)}${qs}`);
}

/** Invites a client. Without email the invitation works for whoever has the code. */
export async function inviteClient(organizationId: string, input: { email?: string } = {}): Promise<CoachClient> {
  const email = input.email?.trim();
  return request<CoachClient>(clientsPath(organizationId), {
    method: 'POST',
    body: email ? { email } : {},
  });
}

export async function getClient(organizationId: string, linkId: string): Promise<CoachClient> {
  return request<CoachClient>(`${clientsPath(organizationId)}/${encodeURIComponent(linkId)}`);
}

/** Archives an active client, or revokes an open invitation. */
export async function archiveClient(organizationId: string, linkId: string): Promise<CoachClient> {
  return request<CoachClient>(`${clientsPath(organizationId)}/${encodeURIComponent(linkId)}/archive`, {
    method: 'POST',
    body: {},
  });
}

export async function getClientOverview(organizationId: string, linkId: string): Promise<ClientOverview> {
  return request<ClientOverview>(`${clientsPath(organizationId)}/${encodeURIComponent(linkId)}/overview`);
}
