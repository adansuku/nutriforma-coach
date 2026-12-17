import React from 'react';
import { render, screen } from '@testing-library/react-native';
import PanelCalendar from '@/app/(coach)/panel/calendar';
import PanelAi from '@/app/(coach)/panel/ai';
import type { CoachClient } from '@/api/clients';
import { ApiError } from '@/api/client';
import {
  alertText,
  apiErrorMessage,
  clientName,
  filterClients,
  formatDate,
  joinParts,
  statusLabel,
  webJoinUrl,
} from './format';
import { isActive, layoutFor } from './nav';
import { canInviteClients, canManageClients, canManageMembers, currentOrganization } from './organization';

const base: CoachClient = {
  id: 'cc',
  organization_id: 'o1',
  status: 'active',
  coach: { id: 'u1', name: 'Ana', email: 'ana@x.com' },
  client: null,
  email: null,
  code: null,
  invite_url: null,
  expires_at: null,
  expired: false,
  engine_plans: false,
  assistant_ids: [],
  accepted_at: null,
  archived_at: null,
  created_at: '2026-12-01T10:00:00Z',
};

describe('coach panel helpers', () => {
  it('picks the first membership as the current organization', () => {
    expect(
      currentOrganization({
        memberships: [
          { id: 'm1', organization_id: 'o1', organization_name: 'Primera', role: 'coach' },
          { id: 'm2', organization_id: 'o2', organization_name: 'Segunda', role: 'owner' },
        ],
      }),
    ).toEqual({ id: 'o1', name: 'Primera', role: 'coach' });
    expect(currentOrganization({ memberships: [] })).toBeNull();
    expect(currentOrganization(null)).toBeNull();
  });

  it('mirrors the permission matrix for the visible actions', () => {
    expect([canInviteClients('owner'), canInviteClients('coach'), canInviteClients('assistant')]).toEqual([true, true, false]);
    expect([canManageClients('owner'), canManageClients('coach'), canManageClients('assistant')]).toEqual([true, true, false]);
    expect([canManageMembers('owner'), canManageMembers('coach'), canManageMembers('assistant')]).toEqual([true, false, false]);
  });

  it('chooses the layout by width', () => {
    expect(layoutFor(1440)).toBe('wide');
    expect(layoutFor(1024)).toBe('wide');
    expect(layoutFor(1023)).toBe('compact');
    expect(layoutFor(768)).toBe('compact');
    expect(layoutFor(767)).toBe('narrow');
  });

  it('marks Inicio only on itself and sections on their sub-routes', () => {
    expect(isActive('/panel', '/panel')).toBe(true);
    expect(isActive('/panel/', '/panel')).toBe(true);
    expect(isActive('/panel/clients', '/panel')).toBe(false);
    expect(isActive('/panel/clients/cc1', '/panel/clients')).toBe(true);
    expect(isActive('/panel/clientsx', '/panel/clients')).toBe(false);
  });

  it('formats dates in words without shifting date-only values', () => {
    expect(formatDate('2026-12-01')).toBe('1 de diciembre de 2026');
    expect(formatDate(null)).toBe('—');
    expect(formatDate('garbage')).toBe('—');
  });

  it('joins only the present parts', () => {
    expect(joinParts(['a', null, '', 'b', undefined, false, 'c'])).toBe('a · b · c');
    expect(joinParts([null])).toBe('');
  });

  it('names a client by name, then email, then invitation email', () => {
    expect(clientName({ client: { id: 'c', name: ' Luis ', email: 'l@x.com' }, email: null })).toBe('Luis');
    expect(clientName({ client: { id: 'c', name: null, email: 'l@x.com' }, email: null })).toBe('l@x.com');
    expect(clientName({ client: null, email: 'pepe@x.com' })).toBe('pepe@x.com');
    expect(clientName({ client: null, email: null })).toBe('Cliente sin nombre');
  });

  it('labels statuses, calling out expired invitations', () => {
    expect(statusLabel({ status: 'active', expired: false })).toBe('Activo');
    expect(statusLabel({ status: 'invited', expired: false })).toBe('Invitado');
    expect(statusLabel({ status: 'invited', expired: true })).toBe('Invitación caducada');
    expect(statusLabel({ status: 'archived', expired: true })).toBe('Archivado');
  });

  it('translates alerts, with the injury area label', () => {
    const alert = { coach_client_id: 'cc', client_name: null, date: '2026-12-01' };
    expect(alertText({ ...alert, kind: 'injury', detail: 'muneca' })).toBe('Lesión nueva: Muñeca');
    expect(alertText({ ...alert, kind: 'injury', detail: 'unknown_area' })).toBe('Lesión nueva: unknown_area');
    expect(alertText({ ...alert, kind: 'injury', detail: null })).toBe('Lesión nueva');
    expect(alertText({ ...alert, kind: 'no_checkin', detail: null })).toBe('Sin check-in desde hace 2 semanas');
    expect(alertText({ ...alert, kind: 'invitation_expired', detail: null })).toBe('Invitación caducada');
  });

  it('filters by status and by name or emails, ignoring case', () => {
    const list: CoachClient[] = [
      { ...base, id: '1', client: { id: 'c1', name: 'Luis', email: 'luis@x.com' } },
      { ...base, id: '2', status: 'invited', email: 'Pepe@x.com' },
      { ...base, id: '3', status: 'archived', client: { id: 'c3', name: 'Óscar', email: 'o@x.com' } },
    ];
    const ids = (items: CoachClient[]) => items.map((item) => item.id);

    expect(ids(filterClients(list, new Set(['active', 'invited']), ''))).toEqual(['1', '2']);
    expect(ids(filterClients(list, new Set(['active', 'invited']), ' pepe '))).toEqual(['2']);
    expect(ids(filterClients(list, new Set(['archived']), 'luis'))).toEqual([]);
  });

  it('builds the web join link with or without the origin', () => {
    expect(webJoinUrl('K7PX9QAM')).toBe('/join/K7PX9QAM');
    expect(webJoinUrl('K7PX9QAM', 'https://app.nutriforma.dev/')).toBe('https://app.nutriforma.dev/join/K7PX9QAM');
  });

  it('shows 422 messages as-is and falls back to i18n otherwise', () => {
    expect(apiErrorMessage(new ApiError(422, 'Mensaje del backend'), 'panel.settings.actionError')).toBe('Mensaje del backend');
    expect(apiErrorMessage(new ApiError(500, 'boom'), 'panel.settings.actionError')).toBe(
      'No pudimos guardar el cambio. Inténtalo de nuevo.',
    );
    expect(apiErrorMessage(new Error('offline'), 'panel.invite.error')).toBe('No pudimos crear la invitación. Inténtalo de nuevo.');
  });
});

describe('coming soon sections', () => {
  it('shows the section title, «Próximamente» and what is coming', async () => {
    render(<PanelCalendar />);

    expect(await screen.findByText('Calendario')).toBeOnTheScreen();
    expect(screen.getByText('Próximamente')).toBeOnTheScreen();
    expect(
      screen.getByText('Planifica el entreno y la dieta de cada cliente, día a día, en su calendario.'),
    ).toBeOnTheScreen();
  });

  it('works for every placeholder section', async () => {
    render(<PanelAi />);

    expect(await screen.findByText('IA')).toBeOnTheScreen();
    expect(screen.getByText('Un asistente que te ayuda a preparar planes y a revisar check-ins.')).toBeOnTheScreen();
  });
});
