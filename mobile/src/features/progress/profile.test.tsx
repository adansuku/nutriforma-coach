import React from 'react';
import { fireEvent, render, screen } from '@testing-library/react-native';
import Profile from '@/app/(app)/profile';

const mockPush = jest.fn();
const mockReplace = jest.fn();
const mockSignOut = jest.fn();
let mockUser: Record<string, unknown> = {};

jest.mock('expo-router', () => ({
  useRouter: () => ({ push: mockPush, replace: mockReplace, back: jest.fn(), canGoBack: () => false }),
}));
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
  });

  it('uses the common header without «back» and shows the plan', () => {
    render(<Profile />);

    expect(screen.getByRole('header', { name: 'Perfil' })).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Atrás' })).toBeNull();
    expect(screen.getByText('Ana')).toBeOnTheScreen();
    expect(screen.getByText('Gratis')).toBeOnTheScreen();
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
      'Tu entrenador: Marta',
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
    expect(screen.getByLabelText('Tu entrenador: Sin entrenador')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Mensajes' })).toBeNull();
  });

  it('shows the coach name as secondary text when linked (NUTRI-044)', () => {
    mockUser = { ...mockUser, coach };
    render(<Profile />);

    expect(screen.getByText('Marta')).toBeOnTheScreen();
    expect(screen.getByLabelText('Tu entrenador: Marta')).toBeOnTheScreen();
  });

  it.each([
    ['Datos y deporte', '/(app)/edit-profile'],
    ['Objetivo con fecha', '/(app)/goal'],
    ['Lesiones', '/(app)/injuries'],
    ['Horario de comidas', '/(app)/meal-times'],
    ['Tu entrenador: Marta', '/(app)/coach'],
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

  it('signs out and returns to login', async () => {
    mockSignOut.mockResolvedValue(undefined);
    render(<Profile />);

    fireEvent.press(screen.getByRole('button', { name: 'Cerrar sesión' }));

    expect(mockSignOut).toHaveBeenCalled();
    await screen.findByText('Ana');
    expect(mockReplace).toHaveBeenCalledWith('/login');
  });
});
