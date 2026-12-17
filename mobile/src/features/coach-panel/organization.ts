import { useMemo } from 'react';
import type { MembershipRole, User } from '@/api/auth';
import { useAuth } from '@/auth/context';

/** The organization the coach panel works on, with the user's role in it. */
export type CurrentOrganization = { id: string; name: string; role: MembershipRole };

/**
 * First membership of the user (the backend lists them oldest first). An
 * organization switcher is out of scope (NUTRI-050), so the oldest one wins.
 */
export function currentOrganization(user: Pick<User, 'memberships'> | null | undefined): CurrentOrganization | null {
  const membership = user?.memberships?.[0];
  if (!membership) return null;
  return { id: membership.organization_id, name: membership.organization_name, role: membership.role };
}

export function useCurrentOrganization(): CurrentOrganization | null {
  const { user } = useAuth();
  const membership = user?.memberships?.[0];
  const id = membership?.organization_id;
  const name = membership?.organization_name;
  const role = membership?.role;

  return useMemo(() => (id && name && role ? { id, name, role } : null), [id, name, role]);
}

// UI mirror of Organizations::PermissionMatrix (docs/03-api §9). The backend
// still authorizes every request; these only hide actions that would be 403.

/** `invite_clients`: owner and coach. */
export function canInviteClients(role: MembershipRole | null | undefined): boolean {
  return role === 'owner' || role === 'coach';
}

/** `assign_plans` (archive a client, revoke its invitation): owner and coach, within their reach. */
export function canManageClients(role: MembershipRole | null | undefined): boolean {
  return role === 'owner' || role === 'coach';
}

/** Members and member invitations: owner only. */
export function canManageMembers(role: MembershipRole | null | undefined): boolean {
  return role === 'owner';
}
