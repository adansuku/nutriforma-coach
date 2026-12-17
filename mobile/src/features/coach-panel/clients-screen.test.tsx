import React from 'react';
import { fireEvent, render, screen, within } from '@testing-library/react-native';
import PanelClients from '@/app/(coach)/panel/clients/index';
import * as clientsApi from '@/api/clients';
import { ApiError } from '@/api/client';

const mockPush = jest.fn();
let mockRole = 'owner';

jest.mock('expo-router', () => ({
  useRouter: () => ({ push: mockPush, navigate: jest.fn(), replace: jest.fn() }),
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

const mockList = clientsApi.listClients as jest.Mock;
const mockInvite = clientsApi.inviteClient as jest.Mock;

const ana = { id: 'u1', name: 'Ana', email: 'ana@x.com' };

function link(overrides: Partial<clientsApi.CoachClient>): clientsApi.CoachClient {
  return {
    id: 'cc',
    organization_id: 'o1',
    status: 'active',
    coach: ana,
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
    ...overrides,
  };
}

const luis = link({
  id: 'cc1',
  client: { id: 'c1', name: 'Luis Pérez', email: 'luis@x.com' },
  accepted_at: '2026-12-02T10:00:00Z',
});
const marta = link({
  id: 'cc2',
  client: { id: 'c2', name: 'Marta', email: 'marta@x.com' },
  accepted_at: '2026-12-03T10:00:00Z',
  coach: { id: 'u9', name: 'Bea', email: 'bea@x.com' },
});
const invited = link({
  id: 'cc3',
  status: 'invited',
  email: 'pepe@x.com',
  code: 'K7PX9QAM',
  invite_url: 'nutriforma://join/K7PX9QAM',
  expires_at: '2026-12-24T10:00:00Z',
});
const archived = link({
  id: 'cc4',
  status: 'archived',
  client: { id: 'c4', name: 'Óscar', email: 'oscar@x.com' },
  archived_at: '2026-12-05T10:00:00Z',
});

describe('coach panel «Clientes»', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockRole = 'owner';
    mockList.mockResolvedValue([invited, luis, marta, archived]);
  });

  it('lists active and invited clients by default with their status', async () => {
    render(<PanelClients />);

    expect(await screen.findByText('Luis Pérez')).toBeOnTheScreen();
    expect(mockList).toHaveBeenCalledWith('o1', ['invited', 'active', 'archived']);
    expect(screen.getByText('pepe@x.com')).toBeOnTheScreen();
    expect(screen.getByRole('link', { name: 'Luis Pérez, Activo. Abrir ficha' })).toBeOnTheScreen();
    expect(screen.getByRole('link', { name: 'pepe@x.com, Invitado. Abrir ficha' })).toBeOnTheScreen();
    expect(screen.queryByText('Óscar')).toBeNull();
    expect(screen.getByText('3 clientes')).toBeOnTheScreen();
    // The owner sees who coaches each client when it is somebody else.
    expect(screen.getByText('Cliente desde el 3 de diciembre de 2026 · Con Bea')).toBeOnTheScreen();
  });

  it('filters by status chips', async () => {
    render(<PanelClients />);
    await screen.findByText('Luis Pérez');

    fireEvent.press(screen.getByRole('button', { name: 'Archivados' }));
    expect(screen.getByText('Óscar')).toBeOnTheScreen();

    fireEvent.press(screen.getByRole('button', { name: 'Activos' }));
    fireEvent.press(screen.getByRole('button', { name: 'Invitados' }));
    expect(screen.queryByText('Luis Pérez')).toBeNull();
    expect(screen.queryByText('pepe@x.com')).toBeNull();
    expect(screen.getByText('Óscar')).toBeOnTheScreen();
  });

  it('never leaves every status unselected', async () => {
    render(<PanelClients />);
    await screen.findByText('Luis Pérez');

    fireEvent.press(screen.getByRole('button', { name: 'Invitados' }));
    fireEvent.press(screen.getByRole('button', { name: 'Activos' }));

    expect(screen.getByRole('button', { name: 'Activos' })).toBeSelected();
    expect(screen.getByText('Luis Pérez')).toBeOnTheScreen();
  });

  it('searches by name or email', async () => {
    render(<PanelClients />);
    await screen.findByText('Luis Pérez');

    fireEvent.changeText(screen.getByLabelText('Buscar por nombre o email'), 'MARTA@');
    expect(screen.getByText('Marta')).toBeOnTheScreen();
    expect(screen.queryByText('Luis Pérez')).toBeNull();

    fireEvent.changeText(screen.getByLabelText('Buscar por nombre o email'), 'nadie');
    expect(screen.getByText('Ningún cliente coincide con «nadie».')).toBeOnTheScreen();
  });

  it('opens the client file', async () => {
    render(<PanelClients />);
    fireEvent.press(await screen.findByRole('link', { name: 'Luis Pérez, Activo. Abrir ficha' }));

    expect(mockPush).toHaveBeenCalledWith({ pathname: '/panel/clients/[id]', params: { id: 'cc1' } });
  });

  it('invites a client and shows the code and links to share', async () => {
    const created = link({
      id: 'cc9',
      status: 'invited',
      email: 'nuevo@x.com',
      code: 'ABCD2345',
      invite_url: 'nutriforma://join/ABCD2345',
      expires_at: '2026-12-24T10:00:00Z',
    });
    mockInvite.mockResolvedValue(created);

    render(<PanelClients />);
    fireEvent.press(await screen.findByRole('button', { name: 'Invitar cliente' }));
    fireEvent.changeText(screen.getByLabelText('Email del cliente (opcional)'), 'nuevo@x.com');
    fireEvent.press(screen.getByRole('button', { name: 'Crear invitación' }));

    expect(await screen.findByText('Invitación creada')).toBeOnTheScreen();
    expect(mockInvite).toHaveBeenCalledWith('o1', { email: 'nuevo@x.com' });
    expect(screen.getByText('ABCD2345')).toBeOnTheScreen();
    expect(screen.getByText('nutriforma://join/ABCD2345')).toBeOnTheScreen();
    expect(screen.getByText('/join/ABCD2345')).toBeOnTheScreen();
    expect(screen.getByText(/Solo podrá aceptarla nuevo@x.com\./)).toBeOnTheScreen();

    fireEvent.press(screen.getByRole('button', { name: 'Cerrar' }));
    // The new invitation is in the list right away.
    expect(screen.getByRole('link', { name: 'nuevo@x.com, Invitado. Abrir ficha' })).toBeOnTheScreen();
  });

  it('creates a code-only invitation without email', async () => {
    mockInvite.mockResolvedValue(
      link({ id: 'cc9', status: 'invited', code: 'ABCD2345', invite_url: 'nutriforma://join/ABCD2345' }),
    );

    render(<PanelClients />);
    fireEvent.press(await screen.findByRole('button', { name: 'Invitar cliente' }));
    fireEvent.press(screen.getByRole('button', { name: 'Crear invitación' }));

    expect(await screen.findByText('ABCD2345')).toBeOnTheScreen();
    expect(mockInvite).toHaveBeenCalledWith('o1', { email: '' });
    expect(screen.getByText(/Sirve para cualquiera que tenga el código\./)).toBeOnTheScreen();
  });

  it('shows the backend message on 422', async () => {
    mockInvite.mockRejectedValue(new ApiError(422, 'Ese email ya es de un cliente de la organización'));

    render(<PanelClients />);
    fireEvent.press(await screen.findByRole('button', { name: 'Invitar cliente' }));
    fireEvent.changeText(screen.getByLabelText('Email del cliente (opcional)'), 'luis@x.com');
    fireEvent.press(screen.getByRole('button', { name: 'Crear invitación' }));

    expect(await screen.findByText('Ese email ya es de un cliente de la organización')).toBeOnTheScreen();
  });

  it('hides «Invitar cliente» from assistants', async () => {
    mockRole = 'assistant';

    render(<PanelClients />);

    expect(await screen.findByText('Luis Pérez')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Invitar cliente' })).toBeNull();
  });

  it('shows an empty state with the invite call to action', async () => {
    mockList.mockResolvedValue([]);

    render(<PanelClients />);

    const card = await screen.findByText('Aún no tienes clientes');
    expect(card).toBeOnTheScreen();
    expect(screen.getAllByRole('button', { name: 'Invitar cliente' }).length).toBeGreaterThan(0);
  });

  it('shows the empty state without the invite call to action to assistants', async () => {
    mockRole = 'assistant';
    mockList.mockResolvedValue([]);

    render(<PanelClients />);

    expect(await screen.findByText('Aún no tienes clientes')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Invitar cliente' })).toBeNull();
  });

  it('shows an error with retry', async () => {
    mockList.mockRejectedValueOnce(new Error('offline'));

    render(<PanelClients />);

    expect(await screen.findByText('No pudimos cargar los datos')).toBeOnTheScreen();
    fireEvent.press(screen.getByText('Reintentar'));
    expect(await screen.findByText('Luis Pérez')).toBeOnTheScreen();
    expect(within(screen.getByRole('link', { name: 'Luis Pérez, Activo. Abrir ficha' })).getByText('Activo')).toBeOnTheScreen();
  });
});
