import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import PanelSettings from '@/app/(coach)/panel/settings';
import * as organizationsApi from '@/api/organizations';
import { ApiError } from '@/api/client';

const mockRefreshUser = jest.fn();
let mockRole = 'owner';

jest.mock('expo-router', () => ({
  useRouter: () => ({ push: jest.fn(), navigate: jest.fn(), replace: jest.fn() }),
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
    refreshUser: mockRefreshUser,
  }),
}));
jest.mock('@/api/organizations');

const mockMembers = organizationsApi.listMemberships as jest.Mock;
const mockInvitations = organizationsApi.listMemberInvitations as jest.Mock;
const mockUpdateRole = organizationsApi.updateMembershipRole as jest.Mock;
const mockRemove = organizationsApi.removeMembership as jest.Mock;
const mockCreateInvitation = organizationsApi.createMemberInvitation as jest.Mock;
const mockRevoke = organizationsApi.revokeMemberInvitation as jest.Mock;

const me = { id: 'm1', organization_id: 'o1', role: 'owner', user: { id: 'u1', name: 'Ana', email: 'ana@x.com' }, created_at: '' };
const bea = { id: 'm2', organization_id: 'o1', role: 'coach', user: { id: 'u2', name: 'Bea', email: 'bea@x.com' }, created_at: '' };
const pending = {
  id: 'i1',
  organization_id: 'o1',
  email: 'carla@x.com',
  role: 'assistant',
  status: 'pending',
  token: 'tok-old',
  expires_at: '2026-12-24T10:00:00Z',
  invited_by_id: 'u1',
  created_at: '2026-12-17T10:00:00Z',
};

describe('coach panel «Ajustes»', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockRole = 'owner';
    mockMembers.mockResolvedValue([me, bea]);
    mockInvitations.mockResolvedValue([pending]);
    mockRefreshUser.mockResolvedValue(undefined);
  });

  it('shows the organization, members and pending invitations to the owner', async () => {
    render(<PanelSettings />);

    expect(await screen.findByText('Ana (tú)')).toBeOnTheScreen();
    expect(screen.getByText('Ana Training')).toBeOnTheScreen();
    expect(screen.getByText('Tu rol: Propietario')).toBeOnTheScreen();
    expect(screen.getByText('Bea')).toBeOnTheScreen();
    expect(screen.getByText('carla@x.com')).toBeOnTheScreen();
    expect(screen.getByText('Asistente · Caduca el 24 de diciembre de 2026')).toBeOnTheScreen();
    // Remove is offered for others, never for yourself.
    expect(screen.getAllByRole('button', { name: 'Quitar' })).toHaveLength(1);
  });

  it('changes a member role', async () => {
    mockUpdateRole.mockResolvedValue({ ...bea, role: 'assistant' });

    render(<PanelSettings />);
    await screen.findByText('Bea');
    // Second member's chips: owner, coach, assistant.
    fireEvent.press(screen.getAllByRole('button', { name: 'Asistente' })[1]);

    await waitFor(() => expect(mockUpdateRole).toHaveBeenCalledWith('o1', 'm2', 'assistant'));
    await waitFor(() => expect(screen.getAllByRole('button', { name: 'Asistente' })[1]).toBeSelected());
    expect(mockRefreshUser).not.toHaveBeenCalled();
  });

  it('shows the backend message when the last owner loses the role', async () => {
    mockUpdateRole.mockRejectedValue(new ApiError(422, 'La organización debe tener al menos un propietario'));

    render(<PanelSettings />);
    await screen.findByText('Bea');
    fireEvent.press(screen.getAllByRole('button', { name: 'Entrenador' })[0]);

    expect(await screen.findByText('La organización debe tener al menos un propietario')).toBeOnTheScreen();
  });

  it('removes a member after confirmation', async () => {
    mockRemove.mockResolvedValue(undefined);

    render(<PanelSettings />);
    await screen.findByText('Bea');
    fireEvent.press(screen.getByRole('button', { name: 'Quitar' }));
    expect(screen.getByText('¿Quitar a Bea de la organización?')).toBeOnTheScreen();
    fireEvent.press(screen.getByRole('button', { name: 'Sí, quitar' }));

    await waitFor(() => expect(screen.queryByText('Bea')).toBeNull());
    expect(mockRemove).toHaveBeenCalledWith('o1', 'm2');
  });

  it('revokes a pending invitation', async () => {
    mockRevoke.mockResolvedValue(undefined);

    render(<PanelSettings />);
    await screen.findByText('carla@x.com');
    fireEvent.press(screen.getByRole('button', { name: 'Revocar' }));

    await waitFor(() => expect(screen.queryByText('carla@x.com')).toBeNull());
    expect(mockRevoke).toHaveBeenCalledWith('o1', 'i1');
    expect(screen.getByText('No hay invitaciones pendientes.')).toBeOnTheScreen();
  });

  it('invites a member and shows the token to share', async () => {
    mockCreateInvitation.mockResolvedValue({ ...pending, id: 'i2', email: 'dani@x.com', role: 'coach', token: 'tok-new' });

    render(<PanelSettings />);
    await screen.findByText('Bea');
    fireEvent.changeText(screen.getByLabelText('Email'), ' dani@x.com ');
    fireEvent.press(screen.getByRole('button', { name: 'Crear invitación' }));

    expect(await screen.findByText('tok-new')).toBeOnTheScreen();
    expect(mockCreateInvitation).toHaveBeenCalledWith('o1', { email: 'dani@x.com', role: 'coach' });
    expect(
      screen.getByText('Invitación creada para dani@x.com. Todavía no enviamos emails: comparte este token.'),
    ).toBeOnTheScreen();
    expect(screen.getByText('dani@x.com')).toBeOnTheScreen();
  });

  it('asks for an email before inviting', async () => {
    render(<PanelSettings />);
    await screen.findByText('Bea');
    fireEvent.press(screen.getByRole('button', { name: 'Crear invitación' }));

    expect(screen.getByText('Escribe el email de la persona que quieres invitar.')).toBeOnTheScreen();
    expect(mockCreateInvitation).not.toHaveBeenCalled();
  });

  it('shows the backend message when the invitation is rejected', async () => {
    mockCreateInvitation.mockRejectedValue(new ApiError(422, 'El email ya es de un miembro'));

    render(<PanelSettings />);
    await screen.findByText('Bea');
    fireEvent.changeText(screen.getByLabelText('Email'), 'bea@x.com');
    fireEvent.press(screen.getByRole('button', { name: 'Crear invitación' }));

    expect(await screen.findByText('El email ya es de un miembro')).toBeOnTheScreen();
  });

  it.each(['coach', 'assistant'])('is read-only for the %s role', async (role) => {
    mockRole = role;

    render(<PanelSettings />);

    expect(await screen.findByText('Bea')).toBeOnTheScreen();
    expect(screen.getByText('Solo el propietario puede cambiar los miembros y las invitaciones.')).toBeOnTheScreen();
    expect(mockInvitations).not.toHaveBeenCalled();
    expect(screen.queryByRole('button', { name: 'Quitar' })).toBeNull();
    expect(screen.queryByRole('button', { name: 'Crear invitación' })).toBeNull();
    expect(screen.queryByText('Invitaciones pendientes')).toBeNull();
    // No role chips (owner-only role changes and member invitations).
    expect(screen.queryByRole('button', { name: 'Asistente' })).toBeNull();
    expect(screen.getByText('Propietario')).toBeOnTheScreen();
  });

  it('shows an error with retry', async () => {
    mockMembers.mockRejectedValueOnce(new Error('offline'));

    render(<PanelSettings />);

    expect(await screen.findByText('No pudimos cargar los datos')).toBeOnTheScreen();
    fireEvent.press(screen.getByText('Reintentar'));
    expect(await screen.findByText('Bea')).toBeOnTheScreen();
  });
});
