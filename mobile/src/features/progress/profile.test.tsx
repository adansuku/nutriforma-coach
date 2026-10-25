import React from 'react';
import { fireEvent, render, screen } from '@testing-library/react-native';
import Profile from '@/app/(app)/profile';

const mockPush = jest.fn();
const mockReplace = jest.fn();
const mockSignOut = jest.fn();

jest.mock('expo-router', () => ({
  useRouter: () => ({ push: mockPush, replace: mockReplace }),
}));
jest.mock('@/auth/context', () => ({
  useAuth: () => ({
    user: { name: 'Ana', email: 'ana@example.com', subscription: 'free' },
    signOut: mockSignOut,
  }),
}));

describe('Profile screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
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

  it('signs out and returns to login', async () => {
    mockSignOut.mockResolvedValue(undefined);

    render(<Profile />);
    fireEvent.press(screen.getByText('Cerrar sesión'));

    expect(mockSignOut).toHaveBeenCalled();
  });
});
