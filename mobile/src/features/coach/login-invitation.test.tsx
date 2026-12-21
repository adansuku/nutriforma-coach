import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Login from '@/app/login';

const mockReplace = jest.fn();
const mockSignIn = jest.fn();
const mockSignUp = jest.fn();
let mockParams: Record<string, string> = {};

jest.mock('expo-router', () => ({
  useRouter: () => ({ replace: mockReplace }),
  useLocalSearchParams: () => mockParams,
}));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ signIn: mockSignIn, signUp: mockSignUp }) }));

function fill(fields: Record<string, string>) {
  for (const [label, value] of Object.entries(fields)) {
    fireEvent.changeText(screen.getByLabelText(label), value);
  }
}

describe('login with a client invitation code (NUTRI-044)', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockSignIn.mockResolvedValue(undefined);
    mockSignUp.mockResolvedValue(undefined);
  });

  it('register mode sends the normalized code with the sign-up', async () => {
    mockParams = { mode: 'register', code: 'k7px9qam' };

    render(<Login />);

    expect(screen.getByText('Código de invitación: K7PX9QAM')).toBeOnTheScreen();
    expect(screen.getByText('Al crear tu cuenta te unirás a tu entrenador.')).toBeOnTheScreen();
    fill({ Nombre: 'Luis', 'Correo electrónico': ' luis@x.com ', Contraseña: 'secret123' });
    fireEvent.press(screen.getByRole('checkbox', { name: /Acepto el tratamiento de mis datos/ }));
    fireEvent.press(screen.getByLabelText('Crear cuenta'));

    await waitFor(() =>
      expect(mockSignUp).toHaveBeenCalledWith('luis@x.com', 'secret123', 'Luis', 'K7PX9QAM'),
    );
    expect(mockReplace).toHaveBeenCalledWith('/');
  });

  it('login mode returns to the invitation after signing in', async () => {
    mockParams = { code: 'K7PX9QAM' };

    render(<Login />);
    fill({ 'Correo electrónico': 'luis@x.com', Contraseña: 'secret123' });
    fireEvent.press(screen.getByLabelText('Entrar'));

    await waitFor(() =>
      expect(mockReplace).toHaveBeenCalledWith({ pathname: '/join/[code]', params: { code: 'K7PX9QAM' } }),
    );
  });

  it('ignores a malformed code', async () => {
    mockParams = { mode: 'register', code: 'nope' };

    render(<Login />);
    expect(screen.queryByText(/Código de invitación/)).toBeNull();
    fill({ Nombre: 'Luis', 'Correo electrónico': 'luis@x.com', Contraseña: 'secret123' });
    fireEvent.press(screen.getByRole('checkbox', { name: /Acepto el tratamiento de mis datos/ }));
    fireEvent.press(screen.getByLabelText('Crear cuenta'));

    await waitFor(() => expect(mockSignUp).toHaveBeenCalledWith('luis@x.com', 'secret123', 'Luis', undefined));
  });

  it('without a code keeps the plain flow', async () => {
    mockParams = {};

    render(<Login />);
    fill({ 'Correo electrónico': 'ana@x.com', Contraseña: 'secret123' });
    fireEvent.press(screen.getByLabelText('Entrar'));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/'));
  });
});
