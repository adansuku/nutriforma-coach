import type { MembershipRole } from '@/api/auth';
import type { ClientStatus, CoachClient } from '@/api/clients';
import { ApiError } from '@/api/client';
import type { DashboardAlert } from '@/api/dashboard';
import { INJURY_AREAS, type I18nOption, type Option } from '@/constants/profile-options';
import { MONTH_KEYS } from '@/features/hoy/hoy';
import { t, type Key } from '@/i18n';

// Pure helpers of the coach panel (NUTRI-050): labels, dates, filters.

/**
 * "2026-12-17" or an ISO timestamp → Date. Date-only strings are read as a
 * local calendar day so they never shift with the time zone.
 */
export function parseDate(iso: string | null | undefined): Date | null {
  if (!iso) return null;
  if (/^\d{4}-\d{2}-\d{2}$/.test(iso)) {
    const [year, month, day] = iso.split('-').map(Number);
    return new Date(year, month - 1, day);
  }
  const date = new Date(iso);
  return Number.isNaN(date.getTime()) ? null : date;
}

/** "17 de diciembre de 2026" — never 17/12. */
export function formatDate(iso: string | null | undefined): string {
  const date = parseDate(iso);
  if (!date) return t('common.unknown');
  return t('panel.date', { day: date.getDate(), month: t(MONTH_KEYS[date.getMonth()]), year: date.getFullYear() });
}

/** Joins the non-empty parts with « · ». */
export function joinParts(parts: (string | null | undefined | false)[]): string {
  return parts.filter((part): part is string => Boolean(part)).reduce((acc, part) =>
    acc ? t('panel.separator', { first: acc, second: part }) : part, '');
}

/** Client name, else their email, else the invitation email, else a neutral label. */
export function clientName(link: Pick<CoachClient, 'client' | 'email'>): string {
  return link.client?.name?.trim() || link.client?.email || link.email || t('panel.unnamedClient');
}

/** Same rule for the dashboard rows, whose name the backend already resolved. */
export function displayClientName(name: string | null | undefined): string {
  return name?.trim() || t('panel.unnamedClient');
}

export function roleLabel(role: MembershipRole): string {
  return t(`panel.role.${role}` as Key);
}

/** Status shown on a badge; an expired invitation is called out. */
export function statusLabel(link: Pick<CoachClient, 'status' | 'expired'>): string {
  if (link.status === 'invited' && link.expired) return t('panel.status.expired');
  return t(`panel.status.${link.status}` as Key);
}

export function optionLabel(options: Option[], value: string | null | undefined): string {
  if (!value) return t('common.unknown');
  return options.find((option) => option.value === value)?.label ?? value;
}

export function i18nOptionLabel(options: I18nOption[], value: string): string {
  const option = options.find((item) => item.value === value);
  return option ? t(option.labelKey) : value;
}

export function injuryAreaLabel(area: string): string {
  return optionLabel(INJURY_AREAS, area);
}

export function alertText(alert: DashboardAlert): string {
  switch (alert.kind) {
    case 'injury':
      return alert.detail ? t('panel.alert.injuryArea', { area: injuryAreaLabel(alert.detail) }) : t('panel.alert.injury');
    case 'invitation_expired':
      return alert.detail ? t('panel.alert.invitationExpiredFor', { email: alert.detail }) : t('panel.alert.invitation_expired');
    case 'no_checkin':
      return t('panel.alert.no_checkin');
    default:
      return t('common.unknown');
  }
}

/** One line under the client's name: since when, invited when or archived when. */
export function clientMeta(link: CoachClient): string {
  switch (link.status) {
    case 'active':
      return t('panel.clients.since', { date: formatDate(link.accepted_at ?? link.created_at) });
    case 'archived':
      return t('panel.clients.archivedOn', { date: formatDate(link.archived_at ?? link.created_at) });
    default:
      return t('panel.clients.invitedOn', { date: formatDate(link.created_at) });
  }
}

/** Client-side filter of the list: status chips + free text over name and emails. */
export function filterClients(clients: CoachClient[], statuses: ReadonlySet<ClientStatus>, query: string): CoachClient[] {
  const needle = query.trim().toLowerCase();
  return clients.filter((link) => {
    if (!statuses.has(link.status)) return false;
    if (!needle) return true;
    return [link.client?.name, link.client?.email, link.email]
      .some((value) => value?.toLowerCase().includes(needle));
  });
}

/**
 * Web join link for an invitation code (`/join/<code>`). With the page origin
 * (web) it is a full URL the client can open; otherwise just the path.
 */
export function webJoinUrl(code: string, origin?: string | null): string {
  const path = `/join/${code}`;
  return origin ? `${origin.replace(/\/$/, '')}${path}` : path;
}

/** Origin of the running web app, or null on native. */
export function webOrigin(): string | null {
  const location = (globalThis as { location?: { origin?: string } }).location;
  return typeof location?.origin === 'string' && location.origin.startsWith('http') ? location.origin : null;
}

/** Business-rule rejections (422) carry a localized message from the API: show it as-is. */
export function apiErrorMessage(error: unknown, fallback: Key): string {
  if (error instanceof ApiError && error.status === 422 && error.message) return error.message;
  return t(fallback);
}

export function initials(name: string): string {
  return name.trim().charAt(0).toUpperCase() || '·';
}
