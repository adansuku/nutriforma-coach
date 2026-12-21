import React from 'react';
import { Linking, ScrollView, StyleSheet } from 'react-native';
import { SafeAreaInsetsContext } from 'react-native-safe-area-context';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import CoachWeb from '@/app/coach-web';
import { API_BASE, ApiError } from '@/api/client';
import { Spacing } from '@/constants/theme';
import { t } from '@/i18n';

const mockReplace = jest.fn();
const mockSignOut = jest.fn();
let mockAuth: Record<string, unknown> = {};

jest.mock('expo-router', () => {
  const { Text } = jest.requireActual('react-native');
  return {
    useRouter: () => ({ replace: mockReplace }),
    Redirect: ({ href }: { href: string }) => <Text>{`redirect:${href}`}</Text>,
  };
});
jest.mock('@/auth/context', () => ({ useAuth: () => mockAuth }));
// Icons load their font asynchronously; they are decoration here.
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));

const coachAccount = { id: 'u2', email: 'ana@x.com', name: 'Ana', role: 'coach', subscription: 'free' };
const athlete = { id: 'u1', email: 'luis@x.com', name: 'Luis', role: 'athlete', subscription: 'free' };

const adminUrl = `${API_BASE}/admin`;

describe('coach-web route', () => {
  let openURL: jest.SpyInstance;

  beforeEach(() => {
    jest.clearAllMocks();
    mockSignOut.mockResolvedValue(undefined);
    openURL = jest.spyOn(Linking, 'openURL').mockResolvedValue(true);
    mockAuth = { user: coachAccount, loading: false, signOut: mockSignOut };
  });

  afterEach(() => openURL.mockRestore());

  it('tells a coach their panel is on the web and shows its address', () => {
    render(<CoachWeb />);

    expect(screen.getByRole('header', { name: 'Tu panel de entrenador está en la web' })).toBeOnTheScreen();
    expect(screen.getByText(/Gestionas a tus clientes/)).toBeOnTheScreen();
    expect(screen.getByText(adminUrl)).toBeOnTheScreen();
    expect(screen.queryByText(/redirect:/)).toBeNull();
  });

  it('opens the web /admin panel', () => {
    render(<CoachWeb />);

    fireEvent.press(screen.getByRole('button', { name: 'Abrir el panel web' }));

    expect(openURL).toHaveBeenCalledWith(adminUrl);
  });

  it('ignores a failed open without crashing', async () => {
    openURL.mockRejectedValue(new Error('no browser'));
    render(<CoachWeb />);

    fireEvent.press(screen.getByRole('button', { name: 'Abrir el panel web' }));
    await act(async () => {});

    expect(openURL).toHaveBeenCalledWith(adminUrl);
    expect(screen.getByText('Tu panel de entrenador está en la web')).toBeOnTheScreen();
  });

  it('signs out and goes to welcome, not to login', async () => {
    const view = render(<CoachWeb />);

    fireEvent.press(screen.getByRole('button', { name: 'Cerrar sesión' }));
    // The provider clears the user once signOut resolves.
    mockAuth = { ...mockAuth, user: null };
    view.rerender(<CoachWeb />);

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/welcome'));
    expect(mockSignOut).toHaveBeenCalledTimes(1);
    expect(screen.queryByText('redirect:/login')).toBeNull();
  });

  it('stays on the notice and says why when signing out fails', async () => {
    mockSignOut.mockRejectedValue(new ApiError(0, t('common.offlineError'), 'offline'));
    render(<CoachWeb />);

    fireEvent.press(screen.getByRole('button', { name: 'Cerrar sesión' }));

    expect(await screen.findByRole('button', { name: 'Cerrar sesión' })).toBeOnTheScreen();
    expect(screen.getByRole('alert')).toHaveTextContent(/No hay conexión/);
    expect(mockReplace).not.toHaveBeenCalled();
  });

  it('keeps the content below the safe area, not a fixed top padding (T8)', () => {
    render(
      <SafeAreaInsetsContext.Provider value={{ top: 47, bottom: 0, left: 0, right: 0 }}>
        <CoachWeb />
      </SafeAreaInsetsContext.Provider>,
    );

    const scroll = screen.UNSAFE_getByType(ScrollView);
    expect(StyleSheet.flatten(scroll.props.contentContainerStyle)).toMatchObject({
      paddingTop: 47 + Spacing.five,
      paddingHorizontal: Spacing.screen,
    });
  });

  it('labels the session spinner while it loads', () => {
    mockAuth = { user: null, loading: true, signOut: mockSignOut };
    render(<CoachWeb />);

    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
    expect(screen.queryByText(/redirect:/)).toBeNull();
    expect(screen.queryByText('Tu panel de entrenador está en la web')).toBeNull();
  });

  it('sends guests to login', () => {
    mockAuth = { user: null, loading: false, signOut: mockSignOut };
    render(<CoachWeb />);

    expect(screen.getByText('redirect:/login')).toBeOnTheScreen();
  });

  it('sends an athlete back to the entry gate', () => {
    mockAuth = { user: athlete, loading: false, signOut: mockSignOut };
    render(<CoachWeb />);

    expect(screen.getByText('redirect:/')).toBeOnTheScreen();
    expect(screen.queryByText('Tu panel de entrenador está en la web')).toBeNull();
  });
});
