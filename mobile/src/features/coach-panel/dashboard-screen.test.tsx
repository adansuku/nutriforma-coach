import React from 'react';
import { fireEvent, render, screen } from '@testing-library/react-native';
import PanelHome from '@/app/(coach)/panel/index';
import * as dashboardApi from '@/api/dashboard';

const mockPush = jest.fn();
const mockNavigate = jest.fn();
let mockMemberships: unknown[] = [];

jest.mock('expo-router', () => ({
  useRouter: () => ({ push: mockPush, navigate: mockNavigate, replace: jest.fn() }),
  useFocusEffect: (callback: () => void) => jest.requireActual('react').useEffect(callback, [callback]),
}));
jest.mock('@/auth/context', () => ({
  useAuth: () => ({ user: { id: 'u1', name: 'Ana', email: 'ana@x.com', role: 'coach', memberships: mockMemberships } }),
}));
jest.mock('@/api/dashboard');

const mockGetDashboard = dashboardApi.getDashboard as jest.Mock;

const owner = [{ id: 'm1', organization_id: 'o1', organization_name: 'Ana Training', role: 'owner' }];

const dashboard = {
  organization_id: 'o1',
  counts: { active_clients: 3, invited_clients: 1 },
  pending_checkins: [
    { coach_client_id: 'cc1', client_name: 'Luis', checkin_id: 'ch1', date: '2026-12-16', week: 4, adherence: 4, energy: 3 },
  ],
  skipped_sessions: [
    { coach_client_id: 'cc2', client_name: 'Marta', session_id: 's1', date: '2026-12-14', name: null, type: 'strength' },
    { coach_client_id: 'cc2', client_name: 'Marta', session_id: 's2', date: '2026-12-13', name: 'Series en cuesta', type: 'run' },
  ],
  alerts: [
    { kind: 'injury', coach_client_id: 'cc1', client_name: 'Luis', date: '2026-12-15', detail: 'rodilla' },
    { kind: 'no_checkin', coach_client_id: 'cc3', client_name: null, date: '2026-11-30', detail: null },
    { kind: 'invitation_expired', coach_client_id: 'cc4', client_name: null, date: '2026-12-10', detail: 'pepe@x.com' },
  ],
};

describe('coach panel «Inicio»', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockMemberships = owner;
  });

  it('greets the coach and shows the counts', async () => {
    mockGetDashboard.mockResolvedValue(dashboard);

    render(<PanelHome />);

    expect(await screen.findByText('Hola, Ana')).toBeOnTheScreen();
    expect(mockGetDashboard).toHaveBeenCalledWith('o1');
    expect(screen.getByRole('link', { name: 'Clientes activos: 3' })).toBeOnTheScreen();
    expect(screen.getByRole('link', { name: 'Invitaciones pendientes: 1' })).toBeOnTheScreen();
  });

  it('lists check-ins, skipped sessions and translated alerts', async () => {
    mockGetDashboard.mockResolvedValue(dashboard);

    render(<PanelHome />);

    expect(await screen.findByText('Check-ins por revisar')).toBeOnTheScreen();
    expect(screen.getByText('Semana 4 · 16 de diciembre de 2026 · Adherencia 4 de 5 · Energía 3 de 5')).toBeOnTheScreen();
    expect(screen.getByText('Fuerza · 14 de diciembre de 2026')).toBeOnTheScreen();
    expect(screen.getByText('Series en cuesta · 13 de diciembre de 2026')).toBeOnTheScreen();
    expect(screen.getByText('Lesión nueva: Rodilla · 15 de diciembre de 2026')).toBeOnTheScreen();
    expect(screen.getByText('Sin check-in desde hace 2 semanas · 30 de noviembre de 2026')).toBeOnTheScreen();
    expect(screen.getByText('Invitación caducada para pepe@x.com · 10 de diciembre de 2026')).toBeOnTheScreen();
    expect(screen.getAllByText('Cliente sin nombre')).toHaveLength(2);
  });

  it('opens the client file from a row', async () => {
    mockGetDashboard.mockResolvedValue(dashboard);

    render(<PanelHome />);
    fireEvent.press(await screen.findByRole('link', { name: /^Luis: Semana 4/ }));

    expect(mockPush).toHaveBeenCalledWith({ pathname: '/panel/clients/[id]', params: { id: 'cc1' } });
  });

  it('shows empty states and a call to action without clients', async () => {
    mockGetDashboard.mockResolvedValue({
      organization_id: 'o1',
      counts: { active_clients: 0, invited_clients: 0 },
      pending_checkins: [],
      skipped_sessions: [],
      alerts: [],
    });

    render(<PanelHome />);

    expect(await screen.findByText('Aún no tienes clientes')).toBeOnTheScreen();
    expect(screen.getByText('No hay check-ins nuevos en los últimos 7 días.')).toBeOnTheScreen();
    expect(screen.getByText('Ninguna sesión sin hacer en los últimos 7 días.')).toBeOnTheScreen();
    expect(screen.getByText('Todo en orden: no hay alertas.')).toBeOnTheScreen();

    fireEvent.press(screen.getByText('Ir a clientes'));
    expect(mockNavigate).toHaveBeenCalledWith('/panel/clients');
  });

  it('does not ask an assistant to invite when there are no clients', async () => {
    mockMemberships = [{ ...owner[0], role: 'assistant' }];
    mockGetDashboard.mockResolvedValue({
      organization_id: 'o1',
      counts: { active_clients: 0, invited_clients: 0 },
      pending_checkins: [],
      skipped_sessions: [],
      alerts: [],
    });

    render(<PanelHome />);

    expect(await screen.findByText('Aún no tienes clientes asignados. Aparecerán aquí cuando te asignen alguno.')).toBeOnTheScreen();
    expect(screen.queryByText(/Invita a tu primer cliente/)).toBeNull();
  });

  it('shows an error with retry when loading fails', async () => {
    mockGetDashboard.mockRejectedValueOnce(new Error('offline')).mockResolvedValue(dashboard);

    render(<PanelHome />);

    expect(await screen.findByText('No pudimos cargar los datos')).toBeOnTheScreen();
    fireEvent.press(screen.getByText('Reintentar'));

    expect(await screen.findByText('Check-ins por revisar')).toBeOnTheScreen();
    expect(mockGetDashboard).toHaveBeenCalledTimes(2);
  });

  it('explains when the coach has no organization', async () => {
    mockMemberships = [];

    render(<PanelHome />);

    expect(await screen.findByText('Aún no perteneces a ninguna organización')).toBeOnTheScreen();
    expect(mockGetDashboard).not.toHaveBeenCalled();
  });
});
