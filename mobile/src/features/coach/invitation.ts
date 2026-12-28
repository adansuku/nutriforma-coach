import type { User } from '@/api/auth';
import type { InvitationStatus } from '@/api/coach';
import { ApiError } from '@/api/client';
import { MONTH_KEYS } from '@/features/hoy/hoy';
import { t, type Key } from '@/i18n';

export const INVITATION_CODE_LENGTH = 8;

/**
 * Normalize what the user typed or pasted into an invitation code: trims,
 * drops spaces and dashes, uppercases, and accepts a full invite link
 * (`nutriforma://join/K7PX9QAM` or `https://…/join/K7PX9QAM`).
 */
export function normalizeInvitationCode(raw: string): string {
  const trimmed = raw.trim();
  const fromLink = trimmed.match(/join\/([^/?#\s]+)/i);
  const code = fromLink ? fromLink[1] : trimmed;
  return code.replace(/[\s-]/g, '').toUpperCase();
}

export function isValidInvitationCode(code: string): boolean {
  return new RegExp(`^[A-Z0-9]{${INVITATION_CODE_LENGTH}}$`).test(code);
}

/**
 * A coached client whose coach has not enabled engine plans: the app must not
 * generate plans (the backend answers 409) and shows a waiting state instead.
 */
export function isCoachManaged(user: Pick<User, 'coach'> | null | undefined): boolean {
  return Boolean(user?.coach && !user.coach.engine_plans);
}

/** Coach name to display; the account name is optional on the backend. */
export function coachDisplayName(name: string | null | undefined): string {
  return name?.trim() || t('coach.unnamed');
}

const STATUS_KEYS: Record<Exclude<InvitationStatus, 'invited'>, Key> = {
  expired: 'coach.status.expired',
  active: 'coach.status.active',
  archived: 'coach.status.archived',
};

/** Why an invitation cannot be accepted, or null when it is still open. */
export function invitationStatusMessage(status: InvitationStatus): string | null {
  return status === 'invited' ? null : t(STATUS_KEYS[status]);
}

function parseDate(iso: string | null | undefined): Date | null {
  if (!iso) return null;
  const date = new Date(iso);
  return Number.isNaN(date.getTime()) ? null : date;
}

export function formatSince(iso: string | null | undefined): string | null {
  const date = parseDate(iso);
  if (!date) return null;
  return t('coach.since', {
    day: date.getDate(),
    month: t(MONTH_KEYS[date.getMonth()]),
    year: date.getFullYear(),
  });
}

export function formatExpires(iso: string | null | undefined): string | null {
  const date = parseDate(iso);
  if (!date) return null;
  return t('coach.invitationExpires', { day: date.getDate(), month: t(MONTH_KEYS[date.getMonth()]) });
}

/**
 * User-facing text for a failed invitation/coach request. Business-rule
 * rejections (422/409) carry a localized reason from the API (expired, email
 * mismatch, already coached…); an unknown code is ours; anything else falls
 * back to the screen's generic message.
 */
export function coachErrorMessage(error: unknown, fallback: Key): string {
  if (error instanceof ApiError) {
    if (error.status === 404) return t('coach.codeNotFound');
    if ((error.status === 422 || error.status === 409) && error.message) return error.message;
  }
  return t(fallback);
}

/** Case-insensitive check that an email-restricted invitation fits this user. */
export function emailMismatch(invitationEmail: string | null, userEmail: string | undefined): boolean {
  if (!invitationEmail || !userEmail) return false;
  return invitationEmail.trim().toLowerCase() !== userEmail.trim().toLowerCase();
}
