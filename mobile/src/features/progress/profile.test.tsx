import React from 'react';
import { fireEvent, render, screen } from '@testing-library/react-native';
import Profile from '@/app/(app)/profile';

const mockPush = jest.fn();
const mockReplace = jest.fn();
const mockSignOut = jest.fn();
let mockUser: Record<string, unknown> = {};

jest.mock('expo-router', () => ({
  useRouter: () => ({ push: mockPush, replace: mockReplace }),
}));
jest.mock('@/auth/context', () => ({
  useAuth: () => ({ user: mockUser, signOut: mockSignOut }),
}));

describe('Profile screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockUser = { name: 'Ana', email: 'ana@example.com', subscription: 'free' };
  });

  it('groups the actions and shows the plan', async () => {
    render(<Profile />);

    expect(screen.getByText('Perfil')).toBeOnTheScreen();
    expect(screen.getByText('Ana')).toBeOnTheScreen();
    expect(screen.getByText('Gratis')).toBeOnTheScreen();
    expect(screen.getByText('Mis datos')).toBeOnTheScreen();
    expect(screen.getByText('Salud')).toBeOnTheScreen();
    expect(screen.getByText('Cuenta')).toBeOnTheScreen();
    expect(screen.getByText('Editar perfil')).toBeOnTheScreen();
    expect(screen.getByText('Lesiones')).toBeOnTheScreen();
    expect(screen.getByText('Cerrar sesión')).toBeOnTheScreen();
  });

  it('navigates to the edit profile and injuries screens', () => {
    render(<Profile />);

    fireEvent.press(screen.getByText('Editar perfil'));
    expect(mockPush).toHaveBeenCalledWith('/(app)/edit-profile');

    fireEvent.press(screen.getByText('Lesiones'));
    expect(mockPush).toHaveBeenCalledWith('/(app)/injuries');
  });

  it('opens the meal times screen from Mis datos (NUTRI-023)', () => {
    render(<Profile />);

    fireEvent.press(screen.getByRole('button', { name: 'Horario de comidas' }));
    expect(mockPush).toHaveBeenCalledWith('/(app)/meal-times');
  });

  it('opens the dated goal screen', () => {
    render(<Profile />);

    fireEvent.press(screen.getByRole('button', { name: 'Objetivo con fecha' }));
    expect(mockPush).toHaveBeenCalledWith('/(app)/goal');
  });

  it('signs out and returns to login', async () => {
    mockSignOut.mockResolvedValue(undefined);

    render(<Profile />);
    fireEvent.press(screen.getByText('Cerrar sesión'));

    expect(mockSignOut).toHaveBeenCalled();
  });

  it('shows the coach row with "Sin entrenador" and opens «Tu entrenador»', () => {
    render(<Profile />);

    expect(screen.getByText('Entrenamiento')).toBeOnTheScreen();
    expect(screen.getByText('Sin entrenador')).toBeOnTheScreen();
    fireEvent.press(screen.getByLabelText('Tu entrenador: Sin entrenador'));
    expect(mockPush).toHaveBeenCalledWith('/(app)/coach');
  });

  it('shows the coach name as secondary text when linked (NUTRI-044)', () => {
    mockUser = {
      ...mockUser,
      coach: { id: 'cc1', coach_name: 'Marta', organization_name: 'Marta Training', engine_plans: false, since: null },
    };

    render(<Profile />);

    expect(screen.getByText('Marta')).toBeOnTheScreen();
    expect(screen.getByLabelText('Tu entrenador: Marta')).toBeOnTheScreen();
  });
});
