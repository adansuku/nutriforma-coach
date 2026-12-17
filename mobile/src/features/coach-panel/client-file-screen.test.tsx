import React from 'react';
import { fireEvent, render, screen } from '@testing-library/react-native';
import PanelClient from '@/app/(coach)/panel/clients/[id]';
import * as clientsApi from '@/api/clients';
import { ApiError } from '@/api/client';

const mockNavigate = jest.fn();
let mockRole = 'owner';

jest.mock('expo-router', () => ({
  useRouter: () => ({ push: jest.fn(), navigate: mockNavigate, replace: jest.fn() }),
  useLocalSearchParams: () => ({ id: 'cc1' }),
  useFocusEffect: (callback: () => void) => jest.requireActual('react').useEffect(callback, [callback]),
}));
jest.mock('@/auth/context', () => ({
  useAuth: () => ({
    user: {
      id: 'u1',
      name: 'Ana',
      email: 'ana@x.com',
      role: 'coach',
      memberships: [{ id: 'm1', organization_id: 'o1', organization_name: 'Ana Training', role: mockRole }],
    },
  }),
}));
jest.mock('@/api/clients');

const mockOverview = clientsApi.getClientOverview as jest.Mock;
const mockArchive = clientsApi.archiveClient as jest.Mock;

const baseLink: clientsApi.CoachClient = {
  id: 'cc1',
  organization_id: 'o1',
  status: 'active',
  coach: { id: 'u1', name: 'Ana', email: 'ana@x.com' },
  client: { id: 'c1', name: 'Luis Pérez', email: 'luis@x.com' },
  email: 'luis@x.com',
  code: null,
  invite_url: null,
  expires_at: null,
  expired: false,
  engine_plans: false,
  assistant_ids: [],
  accepted_at: '2026-12-02T10:00:00Z',
  archived_at: null,
  created_at: '2026-12-01T10:00:00Z',
};

const activeOverview: clientsApi.ClientOverview = {
  client: baseLink,
  profile: {
    id: 'p1',
    user_id: 'c1',
    age: 34,
    sex: 'male',
    weight: 78,
    height: 178,
    body_fat_pct: null,
    goal: 'performance',
    sport: 'trail',
    level: 'intermediate',
    days_per_week: 4,
    session_minutes: 60,
    equipment: 'gym',
    diet_prefs: ['vegetarian'],
    allergies: ['frutos_secos', 'marisco'],
  },
  goals: [
    {
      id: 'g1',
      profile_id: 'p1',
      event_type: 'half_marathon',
      target_date: '2027-03-14',
      target_metric: null,
      starting_level: null,
      priority: 1,
      status: 'active',
      viability: { status: 'ok', message: null, min_weeks_required: null, weeks_available: 12 },
    },
  ],
  injuries: [{ id: 'i1', profile_id: 'p1', area: 'rodilla', note: 'Molestia al bajar' }],
  checkins: [
    {
      id: 'ch1',
      week: 3,
      date: '2026-12-15',
      weight: 77.6,
      energy: 4,
      hunger: 2,
      sleep: 3,
      adherence: 5,
      workouts_done: 4,
      digest_bloating: null,
      digest_transit: null,
      rpe: null,
      performance: null,
      discomfort: null,
    },
  ],
  progress: {
    weight: [
      { date: '2026-12-01', value: 78.4 },
      { date: '2026-12-15', value: 77.6 },
    ],
    adherence: [],
    performance: [],
    energy: [],
  },
  plans: {
    training: { id: 'tp1', origin: 'coach', starts_on: '2026-12-14', ends_on: '2026-12-20' },
    nutrition: null,
  },
};

const invitedOverview: clientsApi.ClientOverview = {
  client: {
    ...baseLink,
    status: 'invited',
    client: null,
    email: null,
    code: 'K7PX9QAM',
    invite_url: 'nutriforma://join/K7PX9QAM',
    expires_at: '2026-12-24T10:00:00Z',
    accepted_at: null,
  },
  profile: null,
  goals: [],
  injuries: [],
  checkins: [],
  progress: { weight: [], adherence: [], performance: [], energy: [] },
  plans: { training: null, nutrition: null },
};

describe('coach panel client file', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockRole = 'owner';
  });

  it('shows the profile, goal, injuries, diet, weight and check-ins of an active client', async () => {
    mockOverview.mockResolvedValue(activeOverview);

    render(<PanelClient />);

    expect(await screen.findByText('Luis Pérez')).toBeOnTheScreen();
    expect(mockOverview).toHaveBeenCalledWith('o1', 'cc1');
    expect(screen.getByText('Activo')).toBeOnTheScreen();
    expect(screen.getByText('luis@x.com · Cliente desde el 2 de diciembre de 2026 · Entrenador: Ana')).toBeOnTheScreen();
    expect(screen.getByText('Rendimiento')).toBeOnTheScreen();
    expect(screen.getByText('Media maratón, el 14 de marzo de 2027')).toBeOnTheScreen();
    expect(screen.getByText('Trail')).toBeOnTheScreen();
    expect(screen.getByText('Intermedio')).toBeOnTheScreen();
    expect(screen.getByText('4 días')).toBeOnTheScreen();
    expect(screen.getByText('Rodilla · Molestia al bajar')).toBeOnTheScreen();
    expect(screen.getByText('Vegetariana')).toBeOnTheScreen();
    expect(screen.getByText('Frutos secos')).toBeOnTheScreen();
    expect(screen.getByText('Pescado y marisco')).toBeOnTheScreen();
    expect(screen.getByText('Último peso: 77,6 kg, el 15 de diciembre de 2026')).toBeOnTheScreen();
    expect(screen.getByText('Semana 3 · 15 de diciembre de 2026')).toBeOnTheScreen();
    expect(screen.getByText('77,6 kg · Adherencia 5 de 5 · Energía 4 de 5')).toBeOnTheScreen();
    expect(screen.getByText('Del entrenador · Del 14 de diciembre de 2026 al 20 de diciembre de 2026')).toBeOnTheScreen();
    expect(screen.getByText('Sin plan')).toBeOnTheScreen();
  });

  it('archives an active client after confirmation', async () => {
    mockOverview.mockResolvedValue(activeOverview);
    mockArchive.mockResolvedValue({ ...baseLink, status: 'archived', archived_at: '2026-12-17T10:00:00Z' });

    render(<PanelClient />);
    fireEvent.press(await screen.findByRole('button', { name: 'Archivar cliente' }));

    expect(screen.getByText('¿Archivar a Luis Pérez?')).toBeOnTheScreen();
    expect(mockArchive).not.toHaveBeenCalled();
    fireEvent.press(screen.getByRole('button', { name: 'Sí, archivar' }));

    expect(await screen.findByText('Este cliente está archivado.')).toBeOnTheScreen();
    expect(mockArchive).toHaveBeenCalledWith('o1', 'cc1');
    expect(screen.queryByRole('button', { name: 'Archivar cliente' })).toBeNull();
  });

  it('shows the backend message when archiving is rejected', async () => {
    mockOverview.mockResolvedValue(activeOverview);
    mockArchive.mockRejectedValue(new ApiError(422, 'El cliente está archivado'));

    render(<PanelClient />);
    fireEvent.press(await screen.findByRole('button', { name: 'Archivar cliente' }));
    fireEvent.press(screen.getByRole('button', { name: 'Sí, archivar' }));

    expect(await screen.findByText('El cliente está archivado')).toBeOnTheScreen();
  });

  it('hides archive from assistants (read only)', async () => {
    mockRole = 'assistant';
    mockOverview.mockResolvedValue(activeOverview);

    render(<PanelClient />);

    expect(await screen.findByText('Luis Pérez')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Archivar cliente' })).toBeNull();
  });

  it('shows a pending invitation card with code and links, and revokes it', async () => {
    mockOverview.mockResolvedValue(invitedOverview);
    mockArchive.mockResolvedValue({ ...invitedOverview.client, status: 'archived', code: null, invite_url: null });

    render(<PanelClient />);

    expect(await screen.findByText('Invitación pendiente')).toBeOnTheScreen();
    expect(screen.getByText('K7PX9QAM')).toBeOnTheScreen();
    expect(screen.getByText('nutriforma://join/K7PX9QAM')).toBeOnTheScreen();
    expect(screen.getByText('/join/K7PX9QAM')).toBeOnTheScreen();
    expect(screen.queryByText('Evolución del peso')).toBeNull();

    fireEvent.press(screen.getByRole('button', { name: 'Revocar invitación' }));
    fireEvent.press(screen.getByRole('button', { name: 'Sí, revocar' }));

    expect(await screen.findByText('Este cliente está archivado.')).toBeOnTheScreen();
    expect(mockArchive).toHaveBeenCalledWith('o1', 'cc1');
  });

  it('shows the invitation code to assistants but not the revoke action', async () => {
    mockRole = 'assistant';
    mockOverview.mockResolvedValue(invitedOverview);

    render(<PanelClient />);

    expect(await screen.findByText('Invitación pendiente')).toBeOnTheScreen();
    expect(screen.getByText('K7PX9QAM')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Revocar invitación' })).toBeNull();
  });

  it('flags an expired invitation', async () => {
    mockOverview.mockResolvedValue({ ...invitedOverview, client: { ...invitedOverview.client, expired: true } });

    render(<PanelClient />);

    expect(await screen.findByText('Invitación caducada')).toBeOnTheScreen();
    expect(screen.getByText('Esta invitación ha caducado. Revócala y crea una nueva desde Clientes.')).toBeOnTheScreen();
  });

  it('says when an active client has no profile yet', async () => {
    mockOverview.mockResolvedValue({ ...activeOverview, profile: null, goals: [], injuries: [] });

    render(<PanelClient />);

    expect(await screen.findByText('Aún no ha completado su perfil.')).toBeOnTheScreen();
    expect(screen.getByText('Sin objetivo definido.')).toBeOnTheScreen();
    expect(screen.getByText('Sin lesiones registradas.')).toBeOnTheScreen();
  });

  it('shows «Cliente no encontrado» on 404', async () => {
    mockOverview.mockRejectedValue(new ApiError(404, 'No encontrado'));

    render(<PanelClient />);

    expect(await screen.findByText('Cliente no encontrado')).toBeOnTheScreen();
    fireEvent.press(screen.getByRole('button', { name: 'Volver a clientes' }));
    expect(mockNavigate).toHaveBeenCalledWith('/panel/clients');
  });

  it('shows an error with retry on other failures', async () => {
    mockOverview.mockRejectedValueOnce(new Error('offline')).mockResolvedValue(activeOverview);

    render(<PanelClient />);

    expect(await screen.findByText('No pudimos cargar los datos')).toBeOnTheScreen();
    fireEvent.press(screen.getByText('Reintentar'));
    expect(await screen.findByText('Luis Pérez')).toBeOnTheScreen();
  });
});
