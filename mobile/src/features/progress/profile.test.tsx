import React from 'react';
import { act, fireEvent, render, screen } from '@testing-library/react-native';
import Profile from '@/app/(app)/profile';
import * as profileApi from '@/api/profile';
import * as sportsApi from '@/api/sports';
import { Colors } from '@/constants/theme';

const mockPush = jest.fn();
const mockReplace = jest.fn();
const mockSignOut = jest.fn();
let mockUser: Record<string, unknown> = {};

jest.mock('expo-router', () => ({
  useRouter: () => ({ push: mockPush, replace: mockReplace, back: jest.fn(), canGoBack: () => false }),
  useFocusEffect: (callback: () => void) => {
    jest.requireActual('react').useEffect(callback, [callback]);
  },
}));
jest.mock('@/api/profile');
jest.mock('@/api/sports');

const mockGetProfile = profileApi.getProfile as jest.Mock;
const mockListSports = sportsApi.listSports as jest.Mock;
const padel = { key: 'padel', name: 'Pádel', icon: 'tennisball-outline', engine_supported: false, session_types: [], metrics: [] };
jest.mock('@/auth/context', () => ({
  useAuth: () => ({ user: mockUser, signOut: mockSignOut }),
}));

const coach = { id: 'cc1', coach_name: 'Marta', organization_name: 'Marta Training', engine_plans: false, since: null };

// Section titles and rows in screen order, as a screen reader walks them.
function outline() {
  const name = (node: { props: { accessibilityLabel?: string; children?: unknown } }) =>
    node.props.accessibilityLabel ?? (typeof node.props.children === 'string' ? node.props.children : '');
  return screen.getAllByRole(/^(header|button)$/).map(name);
}

describe('Profile screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockUser = { name: 'Ana', email: 'ana@example.com', subscription: 'free' };
    // The sport tag loads on its own; the rows never wait for it.
    mockGetProfile.mockReturnValue(new Promise(() => {}));
    mockListSports.mockResolvedValue([padel]);
  });

  it('uses the common header without «back» and shows the plan', () => {
    render(<Profile />);

    expect(screen.getByRole('header', { name: 'Perfil' })).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Atrás' })).toBeNull();
    expect(screen.getByText('Ana')).toBeOnTheScreen();
    // A visible tag, not a surface chip on the surface card (A33).
    expect(screen.getByText('Plan Gratis')).toBeOnTheScreen();
  });

  it('shows the athlete\'s sport as a tag on the card (A37)', async () => {
    mockGetProfile.mockResolvedValue({ id: 'p1', sport: 'padel' });
    render(<Profile />);

    expect(await screen.findByText('Pádel')).toBeOnTheScreen();
  });

  it('keeps the rows usable while the sport loads and offers a retry if it fails', async () => {
    mockGetProfile.mockRejectedValueOnce(new Error('network'));
    render(<Profile />);

    expect(screen.getByRole('button', { name: 'Datos y deporte' })).toBeOnTheScreen();
    expect(await screen.findByText('No pudimos cargar tu deporte.')).toBeOnTheScreen();

    mockGetProfile.mockResolvedValue({ id: 'p1', sport: 'padel' });
    fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));

    expect(await screen.findByText('Pádel')).toBeOnTheScreen();
  });

  it('groups the rows in four titled sections (A6, A32)', () => {
    mockUser = { ...mockUser, coach };
    render(<Profile />);

    expect(outline()).toEqual([
      'Perfil',
      'Mi plan',
      'Datos y deporte',
      'Objetivo con fecha',
      'Lesiones',
      'Horario de comidas',
      'Mi entrenador',
      'Tu entrenador, Marta',
      'Mensajes',
      'Avisos y privacidad',
      'Avisos',
      'Preferencias de avisos',
      'Aviso legal',
      'Privacidad y datos',
      'Cuenta',
      'Cerrar sesión',
    ]);
  });

  it('shows Mensajes only with a coach', () => {
    render(<Profile />);

    expect(screen.getByText('Sin entrenador')).toBeOnTheScreen();
    expect(screen.getByLabelText('Tu entrenador, Sin entrenador')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Mensajes' })).toBeNull();
  });

  it('shows the coach name as secondary text when linked (NUTRI-044)', () => {
    mockUser = { ...mockUser, coach };
    render(<Profile />);

    expect(screen.getByText('Marta')).toBeOnTheScreen();
    expect(screen.getByLabelText('Tu entrenador, Marta')).toBeOnTheScreen();
  });

  it.each([
    ['Datos y deporte', '/(app)/edit-profile'],
    ['Objetivo con fecha', '/(app)/goal'],
    ['Lesiones', '/(app)/injuries'],
    ['Horario de comidas', '/(app)/meal-times'],
    ['Tu entrenador, Marta', '/(app)/coach'],
    ['Mensajes', '/(app)/messages'],
    ['Avisos', '/(app)/notices'],
    ['Preferencias de avisos', '/(app)/notification-preferences'],
    ['Aviso legal', '/(app)/legal'],
    ['Privacidad y datos', '/(app)/privacy'],
  ])('«%s» opens %s', (label, href) => {
    mockUser = { ...mockUser, coach };
    render(<Profile />);

    fireEvent.press(screen.getByRole('button', { name: label }));

    expect(mockPush).toHaveBeenCalledWith(href);
  });

  it('names the legal row like the screen it opens (A32)', () => {
    render(<Profile />);

    expect(screen.getByRole('button', { name: 'Aviso legal' })).toBeOnTheScreen();
    expect(screen.queryByText('Aviso legal y privacidad')).toBeNull();
  });

  it('paints «Cerrar sesión» with the AA danger text (A35)', () => {
    render(<Profile />);

    const label = screen.getByText('Cerrar sesión');
    expect(label).toHaveStyle({ color: Colors.light.dangerText });
  });

  it('asks before signing out, in place, and cancelling keeps the session (A35)', () => {
    render(<Profile />);

    fireEvent.press(screen.getByRole('button', { name: 'Cerrar sesión' }));

    expect(mockSignOut).not.toHaveBeenCalled();
    expect(screen.getByText('¿Cerrar sesión?')).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Cerrar sesión' })).toBeExpanded();
    fireEvent.press(screen.getByRole('button', { name: 'Cancelar' }));

    expect(screen.queryByText('¿Cerrar sesión?')).toBeNull();
    expect(mockSignOut).not.toHaveBeenCalled();
  });

  it('signs out after confirming, busy meanwhile, and returns to login', async () => {
    let finish: () => void = () => {};
    mockSignOut.mockReturnValue(new Promise<void>((resolve) => { finish = resolve; }));
    render(<Profile />);

    fireEvent.press(screen.getByRole('button', { name: 'Cerrar sesión' }));
    fireEvent.press(screen.getByRole('button', { name: 'Sí, cerrar sesión' }));

    expect(mockSignOut).toHaveBeenCalledTimes(1);
    expect(screen.getByRole('button', { name: 'Cancelar' })).toBeDisabled();
    expect(screen.getByRole('button', { name: 'Cerrar sesión' })).toBeDisabled();
    await act(async () => { finish(); });
    expect(mockReplace).toHaveBeenCalledWith('/login');
  });

  it('still goes to login when the server logout fails (the session ends on the device)', async () => {
    mockSignOut.mockRejectedValue(new Error('offline'));
    render(<Profile />);

    fireEvent.press(screen.getByRole('button', { name: 'Cerrar sesión' }));
    await act(async () => { fireEvent.press(screen.getByRole('button', { name: 'Sí, cerrar sesión' })); });

    expect(mockReplace).toHaveBeenCalledWith('/login');
  });
});
