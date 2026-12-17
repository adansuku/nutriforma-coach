import React from 'react';
import { Text } from 'react-native';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import { PanelShell } from './panel-shell';

const mockNavigate = jest.fn();
const mockReplace = jest.fn();
const mockSignOut = jest.fn();
let mockPathname = '/panel';
let mockWidth = 1280;

jest.mock('react-native/Libraries/Utilities/useWindowDimensions', () => ({
  __esModule: true,
  default: () => ({ width: mockWidth, height: 800, scale: 1, fontScale: 1 }),
}));

jest.mock('expo-router', () => ({
  usePathname: () => mockPathname,
  useRouter: () => ({ navigate: mockNavigate, replace: mockReplace, push: jest.fn() }),
}));

// Icons load their font asynchronously; they are decoration here.
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));

jest.mock('react-native-safe-area-context', () => ({
  useSafeAreaInsets: () => ({ top: 0, bottom: 0, left: 0, right: 0 }),
}));

jest.mock('@/auth/context', () => ({
  useAuth: () => ({
    user: {
      id: 'u1',
      email: 'ana@x.com',
      name: 'Ana',
      role: 'coach',
      subscription: 'free',
      memberships: [{ id: 'm1', organization_id: 'o1', organization_name: 'Ana Training', role: 'owner' }],
    },
    signOut: mockSignOut,
  }),
}));

const SECTIONS = ['Inicio', 'Clientes', 'Calendario', 'Biblioteca', 'Bloques', 'Mensajes', 'IA', 'Ajustes'];

function renderShell() {
  return render(
    <PanelShell>
      <Text>contenido</Text>
    </PanelShell>,
  );
}

describe('coach panel shell', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockPathname = '/panel';
    mockWidth = 1280;
    mockSignOut.mockResolvedValue(undefined);
  });

  it('shows the fixed sidebar with every section, the organization and sign out on desktop', () => {
    renderShell();

    for (const label of SECTIONS) {
      expect(screen.getByRole('link', { name: label })).toBeOnTheScreen();
      expect(screen.getByText(label)).toBeOnTheScreen();
    }
    expect(screen.getByText('Ana Training')).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Cerrar sesión' })).toBeOnTheScreen();
    expect(screen.getByText('contenido')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Abrir menú' })).toBeNull();
  });

  it('highlights the active section, including its sub-routes', () => {
    mockPathname = '/panel/clients/cc1';
    renderShell();

    expect(screen.getByRole('link', { name: 'Clientes' })).toBeSelected();
    expect(screen.getByRole('link', { name: 'Inicio' })).not.toBeSelected();
  });

  it('navigates to a section', () => {
    renderShell();

    fireEvent.press(screen.getByRole('link', { name: 'Ajustes' }));

    expect(mockNavigate).toHaveBeenCalledWith('/panel/settings');
  });

  it('collapses to an icon rail between 768 and 1023 px, keeping accessible names', () => {
    mockWidth = 900;
    renderShell();

    expect(screen.getByRole('link', { name: 'Clientes' })).toBeOnTheScreen();
    expect(screen.queryByText('Clientes')).toBeNull();
    expect(screen.queryByRole('button', { name: 'Abrir menú' })).toBeNull();
  });

  it('under 768 px shows a top bar whose menu button opens and closes the drawer', () => {
    mockWidth = 390;
    renderShell();

    expect(screen.queryByRole('link', { name: 'Clientes' })).toBeNull();
    expect(screen.getByText('Ana Training')).toBeOnTheScreen();

    fireEvent.press(screen.getByRole('button', { name: 'Abrir menú' }));
    for (const label of SECTIONS) {
      expect(screen.getByRole('link', { name: label })).toBeOnTheScreen();
    }

    fireEvent.press(screen.getAllByRole('button', { name: 'Cerrar menú' })[0]);
    expect(screen.queryByRole('link', { name: 'Clientes' })).toBeNull();
  });

  it('closes the drawer after choosing a section', () => {
    mockWidth = 390;
    renderShell();

    fireEvent.press(screen.getByRole('button', { name: 'Abrir menú' }));
    fireEvent.press(screen.getByRole('link', { name: 'Clientes' }));

    expect(mockNavigate).toHaveBeenCalledWith('/panel/clients');
    expect(screen.queryByRole('link', { name: 'Clientes' })).toBeNull();
  });

  it('signs out and goes to login', async () => {
    renderShell();

    fireEvent.press(screen.getByRole('button', { name: 'Cerrar sesión' }));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/login'));
    expect(mockSignOut).toHaveBeenCalled();
  });
});
