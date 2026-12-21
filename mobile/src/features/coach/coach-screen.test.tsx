import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import Coach from '@/app/(app)/coach';
import * as coachApi from '@/api/coach';
import { ApiError } from '@/api/client';
import { Colors } from '@/constants/theme';

const mockRefreshUser = jest.fn();
const mockPush = jest.fn();

jest.mock('expo-router', () => ({
  useRouter: () => ({ back: jest.fn(), push: mockPush, replace: jest.fn(), canGoBack: () => true }),
  useFocusEffect: (callback: () => void) => jest.requireActual('react').useEffect(callback, [callback]),
}));
jest.mock('@/auth/context', () => ({
  useAuth: () => ({ user: { email: 'luis@x.com', name: 'Luis' }, refreshUser: mockRefreshUser }),
}));
jest.mock('@/api/coach');

const mockGetCoach = coachApi.getCoach as jest.Mock;
const mockUnlinkCoach = coachApi.unlinkCoach as jest.Mock;
const mockPreview = coachApi.previewClientInvitation as jest.Mock;
const mockAccept = coachApi.acceptClientInvitation as jest.Mock;

const link = {
  id: 'cc1',
  coach_name: 'Ana',
  organization_name: 'Ana Training',
  engine_plans: false,
  since: '2026-12-01T12:00:00',
};

const preview = {
  coach_name: 'Ana',
  organization_name: 'Ana Training',
  email: null,
  status: 'invited',
  expires_at: '2026-12-23T12:00:00',
};

const unlinked = { coach: null, pending_invitations: [] };

function typeCode(value: string) {
  fireEvent.changeText(screen.getByLabelText('Código de invitación'), value);
  fireEvent.press(screen.getByText('Ver invitación'));
}

describe('«Tu entrenador» screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockRefreshUser.mockResolvedValue(undefined);
  });

  it('shows the linked coach with organization, start date and who prepares the plans', async () => {
    mockGetCoach.mockResolvedValue({ coach: link, pending_invitations: [] });

    render(<Coach />);

    expect(await screen.findByText('Ana')).toBeOnTheScreen();
    expect(screen.getByText('Ana Training')).toBeOnTheScreen();
    expect(screen.getByText('Contigo desde el 1 de diciembre de 2026')).toBeOnTheScreen();
    expect(screen.getByText('Tu entrenador prepara tus planes de entreno y comida.')).toBeOnTheScreen();
    expect(screen.getByText('Desvincularme')).toBeOnTheScreen();
    expect(screen.queryByLabelText('Código de invitación')).toBeNull();
  });

  it('offers writing to the coach above «Desvincularme» and opens Mensajes (A59)', async () => {
    mockGetCoach.mockResolvedValue({ coach: link, pending_invitations: [] });

    render(<Coach />);

    const write = await screen.findByRole('button', { name: 'Escribir a tu entrenador' });
    const buttons = screen.getAllByRole('button').map((button) => button.props.accessibilityLabel);
    expect(buttons.indexOf('Escribir a tu entrenador')).toBeLessThan(buttons.indexOf('Desvincularme'));

    fireEvent.press(write);
    expect(mockPush).toHaveBeenCalledWith('/(app)/messages');
  });

  it('has no «Escribir a tu entrenador» without a coach', async () => {
    mockGetCoach.mockResolvedValue(unlinked);

    render(<Coach />);

    expect(await screen.findByLabelText('Código de invitación')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Escribir a tu entrenador' })).toBeNull();
  });

  it('keeps the header with «back» while loading (A7)', () => {
    mockGetCoach.mockReturnValue(new Promise(() => {}));

    render(<Coach />);

    expect(screen.getByRole('header', { name: 'Tu entrenador' })).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Atrás' })).toBeOnTheScreen();
  });

  it('asks for confirmation before unlinking, then refreshes the user', async () => {
    mockGetCoach.mockResolvedValueOnce({ coach: link, pending_invitations: [] }).mockResolvedValue(unlinked);
    mockUnlinkCoach.mockResolvedValue(undefined);

    render(<Coach />);
    fireEvent.press(await screen.findByText('Desvincularme'));

    expect(screen.getByText('¿Dejar de entrenar con Ana?')).toBeOnTheScreen();
    expect(mockUnlinkCoach).not.toHaveBeenCalled();

    fireEvent.press(screen.getByText('Sí, desvincularme'));

    expect(await screen.findByText('Ya no tienes entrenador. Tus datos siguen siendo tuyos.')).toBeOnTheScreen();
    expect(mockUnlinkCoach).toHaveBeenCalledTimes(1);
    expect(mockRefreshUser).toHaveBeenCalled();
    expect(screen.getByText('Aún no tienes entrenador')).toBeOnTheScreen();
  });

  it('confirms unlinking with the shared danger button (A55)', async () => {
    mockGetCoach.mockResolvedValue({ coach: link, pending_invitations: [] });

    render(<Coach />);
    fireEvent.press(await screen.findByText('Desvincularme'));

    const confirm = screen.getByRole('button', { name: 'Sí, desvincularme' });
    expect(StyleSheet.flatten(confirm.props.style).backgroundColor).toBe(Colors.light.danger);
    // The entry point hides while the confirmation is open.
    expect(screen.queryByText('Desvincularme')).toBeNull();
  });

  it('shows a skeleton while loading and no code form', () => {
    mockGetCoach.mockReturnValue(new Promise(() => {}));

    render(<Coach />);

    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
    expect(screen.queryByLabelText('Código de invitación')).toBeNull();
  });

  it('paints the code field against the surface card so it reads as empty (A58)', async () => {
    mockGetCoach.mockResolvedValue(unlinked);

    render(<Coach />);

    expect(await screen.findByLabelText('Código de invitación')).toHaveStyle({ backgroundColor: Colors.light.background });
  });

  it('cancelling the confirmation keeps the link', async () => {
    mockGetCoach.mockResolvedValue({ coach: link, pending_invitations: [] });

    render(<Coach />);
    fireEvent.press(await screen.findByText('Desvincularme'));
    fireEvent.press(screen.getByText('Cancelar'));

    expect(screen.queryByText('¿Dejar de entrenar con Ana?')).toBeNull();
    expect(mockUnlinkCoach).not.toHaveBeenCalled();
  });

  it('shows an inline error when unlinking fails', async () => {
    mockGetCoach.mockResolvedValue({ coach: link, pending_invitations: [] });
    mockUnlinkCoach.mockRejectedValue(new ApiError(500, 'boom'));

    render(<Coach />);
    fireEvent.press(await screen.findByText('Desvincularme'));
    fireEvent.press(screen.getByText('Sí, desvincularme'));

    expect(await screen.findByText('No pudimos desvincularte. Inténtalo de nuevo.')).toBeOnTheScreen();
    expect(mockRefreshUser).not.toHaveBeenCalled();
  });

  it('without a coach, validates the code length before calling the API', async () => {
    mockGetCoach.mockResolvedValue(unlinked);

    render(<Coach />);
    await screen.findByText('Aún no tienes entrenador');
    typeCode('abc12');

    expect(await screen.findByText('El código tiene 8 letras y números. Revísalo.')).toBeOnTheScreen();
    expect(mockPreview).not.toHaveBeenCalled();
  });

  it('previews a normalized code and accepts the invitation', async () => {
    mockGetCoach
      .mockResolvedValueOnce(unlinked)
      .mockResolvedValue({ coach: link, pending_invitations: [] });
    mockPreview.mockResolvedValue(preview);
    mockAccept.mockResolvedValue(link);

    render(<Coach />);
    await screen.findByText('Aún no tienes entrenador');
    typeCode('  k7px9qam ');

    expect(await screen.findByText('Invitación de Ana')).toBeOnTheScreen();
    expect(mockPreview).toHaveBeenCalledWith('K7PX9QAM');
    expect(screen.getByText('Caduca el 23 de diciembre.')).toBeOnTheScreen();

    fireEvent.press(screen.getByText('Aceptar invitación'));

    expect(await screen.findByText('Ya entrenas con Ana.')).toBeOnTheScreen();
    expect(mockAccept).toHaveBeenCalledWith('K7PX9QAM');
    expect(mockRefreshUser).toHaveBeenCalled();
    expect(screen.getByText('Desvincularme')).toBeOnTheScreen();
  });

  it('shows the API reason inline when accepting is rejected', async () => {
    mockGetCoach.mockResolvedValue(unlinked);
    mockPreview.mockResolvedValue(preview);
    mockAccept.mockRejectedValue(new ApiError(422, 'Ya tienes un entrenador activo'));

    render(<Coach />);
    await screen.findByText('Aún no tienes entrenador');
    typeCode('K7PX9QAM');
    fireEvent.press(await screen.findByText('Aceptar invitación'));

    expect(await screen.findByText('Ya tienes un entrenador activo')).toBeOnTheScreen();
    expect(mockRefreshUser).not.toHaveBeenCalled();
  });

  it('shows "not found" inline for an unknown code', async () => {
    mockGetCoach.mockResolvedValue(unlinked);
    mockPreview.mockRejectedValue(new ApiError(404, 'Not found'));

    render(<Coach />);
    await screen.findByText('Aún no tienes entrenador');
    typeCode('ZZZZ2222');

    expect(await screen.findByText('No encontramos ninguna invitación con ese código.')).toBeOnTheScreen();
  });

  it('hides accept for an expired invitation', async () => {
    mockGetCoach.mockResolvedValue(unlinked);
    mockPreview.mockResolvedValue({ ...preview, status: 'expired' });

    render(<Coach />);
    await screen.findByText('Aún no tienes entrenador');
    typeCode('K7PX9QAM');

    expect(
      await screen.findByText('Esta invitación ha caducado. Pide a tu entrenador un código nuevo.'),
    ).toBeOnTheScreen();
    expect(screen.queryByText('Aceptar invitación')).toBeNull();

    fireEvent.press(screen.getByText('Usar otro código'));
    expect(screen.getByLabelText('Código de invitación')).toBeOnTheScreen();
  });

  it('hides accept when the invitation is for another email', async () => {
    mockGetCoach.mockResolvedValue(unlinked);
    mockPreview.mockResolvedValue({ ...preview, email: 'otra@x.com' });

    render(<Coach />);
    await screen.findByText('Aún no tienes entrenador');
    typeCode('K7PX9QAM');

    expect(
      await screen.findByText('Esta invitación es para otra cuenta (otra@x.com). Entra con esa cuenta para aceptarla.'),
    ).toBeOnTheScreen();
    expect(screen.queryByText('Aceptar invitación')).toBeNull();
  });

  it('lists pending invitations addressed to the user and accepts one', async () => {
    mockGetCoach
      .mockResolvedValueOnce({
        coach: null,
        pending_invitations: [
          { code: 'K7PX9QAM', coach_name: 'Ana', organization_name: 'Ana Training', expires_at: null },
        ],
      })
      .mockResolvedValue({ coach: link, pending_invitations: [] });
    mockAccept.mockResolvedValue(link);

    render(<Coach />);

    expect(await screen.findByText('Invitaciones para ti')).toBeOnTheScreen();
    fireEvent.press(screen.getByText('Aceptar invitación'));

    await waitFor(() => expect(mockAccept).toHaveBeenCalledWith('K7PX9QAM'));
    expect(await screen.findByText('Ya entrenas con Ana.')).toBeOnTheScreen();
  });

  it('offers a retry when loading fails', async () => {
    mockGetCoach.mockRejectedValueOnce(new Error('network')).mockResolvedValue(unlinked);

    render(<Coach />);

    expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
    // Never the code form on a load error.
    expect(screen.queryByLabelText('Código de invitación')).toBeNull();
    fireEvent.press(screen.getByText('Reintentar'));

    expect(await screen.findByText('Aún no tienes entrenador')).toBeOnTheScreen();
  });

  it('says to check the connection when offline, without the code form', async () => {
    mockGetCoach.mockRejectedValueOnce(new ApiError(0, 'offline', 'offline')).mockResolvedValue(unlinked);

    render(<Coach />);

    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
    expect(screen.getByText('Comprueba tu conexión a internet y pulsa Reintentar.')).toBeOnTheScreen();
    expect(screen.queryByLabelText('Código de invitación')).toBeNull();
    fireEvent.press(screen.getByText('Reintentar'));
    expect(await screen.findByText('Aún no tienes entrenador')).toBeOnTheScreen();
    expect(mockGetCoach).toHaveBeenCalledTimes(2);
  });
});

describe('«Tu entrenador»: codes the viewer cannot accept (NUTRI-105)', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockGetCoach.mockResolvedValue(unlinked);
  });

  it.each([
    ['own', /Este es tu propio código de invitación/],
    ['member', /Formas parte del equipo de Ana Training/],
  ])('%s code: explains it and offers no accept button', async (viewerRelation, message) => {
    mockPreview.mockResolvedValue({ ...preview, viewer_relation: viewerRelation });

    render(<Coach />);
    await screen.findByText('Aún no tienes entrenador');
    typeCode('K7PX9QAM');

    expect(await screen.findByText(message)).toBeOnTheScreen();
    expect(screen.queryByText('Aceptar invitación')).toBeNull();
    fireEvent.press(screen.getByText('Usar otro código'));
    expect(screen.getByLabelText('Código de invitación')).toBeOnTheScreen();
  });
});
