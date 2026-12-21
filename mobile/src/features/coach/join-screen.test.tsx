import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Join from '@/app/join/[code]';
import * as coachApi from '@/api/coach';
import { ApiError } from '@/api/client';

const mockPush = jest.fn();
const mockReplace = jest.fn();
const mockRefreshUser = jest.fn();
let mockCode = 'k7px9qam';
let mockAuth: Record<string, unknown> = {};

jest.mock('expo-router', () => ({
  useRouter: () => ({ push: mockPush, replace: mockReplace }),
  useLocalSearchParams: () => ({ code: mockCode }),
}));
jest.mock('@/auth/context', () => ({ useAuth: () => mockAuth }));
jest.mock('@/api/coach');

const mockPreview = coachApi.previewClientInvitation as jest.Mock;
const mockAccept = coachApi.acceptClientInvitation as jest.Mock;

const preview = {
  coach_name: 'Ana',
  organization_name: 'Ana Training',
  email: null,
  status: 'invited',
  expires_at: null,
};

const link = { id: 'cc1', coach_name: 'Ana', organization_name: 'Ana Training', engine_plans: false, since: null };

describe('join/[code] route', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCode = 'k7px9qam';
    mockRefreshUser.mockResolvedValue(undefined);
    mockPreview.mockResolvedValue(preview);
    mockAuth = { user: null, hasProfile: null, loading: false, refreshUser: mockRefreshUser };
  });

  it('logged out: previews the normalized code and offers to create an account with it', async () => {
    render(<Join />);

    expect(await screen.findByText('Invitación de Ana')).toBeOnTheScreen();
    expect(mockPreview).toHaveBeenCalledWith('K7PX9QAM');
    expect(screen.queryByText('Aceptar invitación')).toBeNull();

    fireEvent.press(screen.getByText('Crear cuenta y unirme'));
    expect(mockPush).toHaveBeenCalledWith({
      pathname: '/login',
      params: { mode: 'register', code: 'K7PX9QAM' },
    });

    fireEvent.press(screen.getByText('Ya tengo cuenta · Entrar'));
    expect(mockPush).toHaveBeenCalledWith({ pathname: '/login', params: { code: 'K7PX9QAM' } });
  });

  it('logged out: a closed invitation offers no sign-up', async () => {
    mockPreview.mockResolvedValue({ ...preview, status: 'archived' });

    render(<Join />);

    expect(await screen.findByText('Esta invitación ya no está disponible.')).toBeOnTheScreen();
    expect(screen.queryByText('Crear cuenta y unirme')).toBeNull();
  });

  it('logged in: accepts, refreshes the user and opens «Tu entrenador»', async () => {
    mockAuth = { ...mockAuth, user: { email: 'luis@x.com' }, hasProfile: true };
    mockAccept.mockResolvedValue(link);

    render(<Join />);
    fireEvent.press(await screen.findByText('Aceptar invitación'));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/(app)/coach'));
    expect(mockAccept).toHaveBeenCalledWith('K7PX9QAM');
    expect(mockRefreshUser).toHaveBeenCalled();
  });

  it('logged in without a profile: lets the entry gate route to onboarding', async () => {
    mockAuth = { ...mockAuth, user: { email: 'luis@x.com' }, hasProfile: false };
    mockAccept.mockResolvedValue(link);

    render(<Join />);
    fireEvent.press(await screen.findByText('Aceptar invitación'));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/'));
  });

  it('logged in: shows the API reason when the accept is rejected', async () => {
    mockAuth = { ...mockAuth, user: { email: 'luis@x.com' }, hasProfile: true };
    mockAccept.mockRejectedValue(new ApiError(422, 'La invitación ha caducado'));

    render(<Join />);
    fireEvent.press(await screen.findByText('Aceptar invitación'));

    expect(await screen.findByText('La invitación ha caducado')).toBeOnTheScreen();
    expect(mockReplace).not.toHaveBeenCalled();
  });

  it('logged in with a coach already: no accept, link to the current coach', async () => {
    mockAuth = { ...mockAuth, user: { email: 'luis@x.com', coach: { ...link, coach_name: 'Marta' } }, hasProfile: true };

    render(<Join />);

    expect(
      await screen.findByText('Ya entrenas con Marta. Desvincúlate antes de aceptar otra invitación.'),
    ).toBeOnTheScreen();
    expect(screen.queryByText('Aceptar invitación')).toBeNull();
    fireEvent.press(screen.getByText('Ver mi entrenador'));
    expect(mockReplace).toHaveBeenCalledWith('/(app)/coach');
  });

  it('own invitation (coach account): explains it, offers no accept and can leave', async () => {
    mockAuth = { ...mockAuth, user: { email: 'ana@x.com', role: 'coach' }, hasProfile: false };
    mockPreview.mockResolvedValue({ ...preview, viewer_relation: 'own' });

    render(<Join />);

    expect(await screen.findByText(/Este es tu propio código de invitación/)).toBeOnTheScreen();
    expect(screen.getByRole('header', { name: 'Invitación de tu equipo' })).toBeOnTheScreen();
    expect(screen.queryByText('Aceptar invitación')).toBeNull();
    fireEvent.press(screen.getByText('Ir al inicio'));
    expect(mockReplace).toHaveBeenCalledWith('/');
  });

  it('team invitation: tells a member they cannot accept it, even with a coach', async () => {
    mockAuth = { ...mockAuth, user: { email: 'eva@x.com', coach: link }, hasProfile: true };
    mockPreview.mockResolvedValue({ ...preview, viewer_relation: 'member', status: 'expired' });

    render(<Join />);

    expect(
      await screen.findByText('Formas parte del equipo de Ana Training, así que no puedes aceptar esta invitación.'),
    ).toBeOnTheScreen();
    expect(screen.queryByText('Aceptar invitación')).toBeNull();
    expect(screen.queryByText(/ha caducado/)).toBeNull();
  });

  it('shows "not found" for an unknown code', async () => {
    mockPreview.mockRejectedValue(new ApiError(404, 'Not found'));

    render(<Join />);

    expect(await screen.findByText('Invitación no encontrada')).toBeOnTheScreen();
    fireEvent.press(screen.getByText('Ir al inicio'));
    expect(mockReplace).toHaveBeenCalledWith('/');
  });

  it('does not call the API for a malformed code', async () => {
    mockCode = 'abc';

    render(<Join />);

    expect(await screen.findByText('Invitación no encontrada')).toBeOnTheScreen();
    expect(mockPreview).not.toHaveBeenCalled();
  });

  it('offers a retry and says what to do on a server error (A31)', async () => {
    mockPreview.mockRejectedValueOnce(new ApiError(500, 'boom')).mockResolvedValue(preview);

    render(<Join />);

    expect(await screen.findByText('No pudimos comprobar la invitación')).toBeOnTheScreen();
    expect(screen.getByText('Algo no ha ido bien por nuestra parte. Inténtalo dentro de un rato.')).toBeOnTheScreen();
    fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));
    expect(await screen.findByText('Invitación de Ana')).toBeOnTheScreen();
  });

  it('tells an offline user to check the connection', async () => {
    mockPreview.mockRejectedValueOnce(new ApiError(0, 'offline', 'offline'));

    render(<Join />);

    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
    expect(screen.getByText('Comprueba tu conexión a internet y pulsa Reintentar.')).toBeOnTheScreen();
    expect(screen.queryByText('Invitación no encontrada')).toBeNull();
  });

  it('labels the loading state', () => {
    mockPreview.mockReturnValue(new Promise(() => {}));

    render(<Join />);

    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
  });
});
