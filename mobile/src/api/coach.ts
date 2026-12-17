import { request } from './client';

/** Active coach link of the signed-in client (mirrors the backend `coach` object). */
export type CoachLink = {
  id: string; // coach_client id
  coach_name: string | null; // users.name is nullable
  organization_name: string;
  // false → the coach prepares the plans and the engine must not generate them.
  engine_plans: boolean;
  since: string | null;
};

/** Invitation addressed to the signed-in user's email, still open. */
export type PendingInvitation = {
  code: string;
  coach_name: string | null;
  organization_name: string;
  expires_at: string | null;
};

export type CoachStatus = {
  coach: CoachLink | null;
  pending_invitations: PendingInvitation[];
};

export type InvitationStatus = 'invited' | 'active' | 'archived' | 'expired';

/** Public preview of a client invitation (`GET /client-invitations/:code`). */
export type InvitationPreview = {
  coach_name: string | null;
  organization_name: string;
  email: string | null; // set when the invitation is restricted to one email
  status: InvitationStatus;
  expires_at: string | null;
  // Set when the signed-in viewer cannot accept it: they sent it ('own') or
  // belong to the inviting organization ('member'). Null when logged out.
  viewer_relation: ViewerRelation | null;
};

export type ViewerRelation = 'own' | 'member';

export async function getCoach(): Promise<CoachStatus> {
  const res = await request<Partial<CoachStatus>>('/coach');
  return { coach: res.coach ?? null, pending_invitations: res.pending_invitations ?? [] };
}

export async function unlinkCoach(): Promise<void> {
  return request<void>('/coach', { method: 'DELETE' });
}

// Public endpoint: works logged out. The JWT is sent when there is one so the
// backend can tell the viewer's own invitation apart (`viewer_relation`).
export async function previewClientInvitation(code: string): Promise<InvitationPreview> {
  return request<InvitationPreview>(`/client-invitations/${encodeURIComponent(code)}`);
}

export async function acceptClientInvitation(code: string): Promise<CoachLink> {
  const res = await request<{ coach: CoachLink }>(
    `/client-invitations/${encodeURIComponent(code)}/accept`,
    { method: 'POST', body: {} },
  );
  return res.coach;
}
