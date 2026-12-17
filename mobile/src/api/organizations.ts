import type { MembershipRole } from './auth';
import { request } from './client';

// Coach platform: organizations, members and member invitations (NUTRI-043,
// docs/03-api §9). Mirrors OrganizationSerializer, MembershipSerializer and
// InvitationSerializer.

/** Organization as seen by one of its members; `role` is the caller's role in it. */
export type Organization = {
  id: string;
  name: string;
  role: MembershipRole;
  created_at: string;
};

export type Person = { id: string; name: string | null; email: string };

export type Membership = {
  id: string;
  organization_id: string;
  role: MembershipRole;
  user: Person;
  created_at: string;
};

/** Roles a member can be invited with (never `owner`). */
export type InvitableRole = Exclude<MembershipRole, 'owner'>;

export type MemberInvitationStatus = 'pending' | 'accepted' | 'revoked' | 'expired';

/** Member invitation (owner only). There is no email yet: the owner shares the `token`. */
export type MemberInvitation = {
  id: string;
  organization_id: string;
  email: string;
  role: InvitableRole;
  status: MemberInvitationStatus;
  token: string;
  expires_at: string;
  invited_by_id: string | null;
  created_at: string;
};

const org = (organizationId: string) => `/organizations/${encodeURIComponent(organizationId)}`;

export async function listOrganizations(): Promise<Organization[]> {
  return request<Organization[]>('/organizations');
}

export async function getOrganization(organizationId: string): Promise<Organization> {
  return request<Organization>(org(organizationId));
}

export async function listMemberships(organizationId: string): Promise<Membership[]> {
  return request<Membership[]>(`${org(organizationId)}/memberships`);
}

export async function updateMembershipRole(
  organizationId: string,
  membershipId: string,
  role: MembershipRole,
): Promise<Membership> {
  return request<Membership>(`${org(organizationId)}/memberships/${encodeURIComponent(membershipId)}`, {
    method: 'PATCH',
    body: { membership: { role } },
  });
}

export async function removeMembership(organizationId: string, membershipId: string): Promise<void> {
  return request<void>(`${org(organizationId)}/memberships/${encodeURIComponent(membershipId)}`, {
    method: 'DELETE',
  });
}

/** Pending member invitations only (owner). */
export async function listMemberInvitations(organizationId: string): Promise<MemberInvitation[]> {
  return request<MemberInvitation[]>(`${org(organizationId)}/invitations`);
}

export async function createMemberInvitation(
  organizationId: string,
  input: { email: string; role: InvitableRole },
): Promise<MemberInvitation> {
  return request<MemberInvitation>(`${org(organizationId)}/invitations`, {
    method: 'POST',
    body: { invitation: input },
  });
}

export async function revokeMemberInvitation(organizationId: string, invitationId: string): Promise<void> {
  return request<void>(`${org(organizationId)}/invitations/${encodeURIComponent(invitationId)}`, {
    method: 'DELETE',
  });
}
