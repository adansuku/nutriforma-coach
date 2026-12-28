import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Login from '@/app/login';

const mockSignUp = jest.fn().mockResolvedValue(undefined);
const mockSignIn = jest.fn().mockResolvedValue(undefined);

jest.mock('expo-router', () => ({
  useRouter: () => ({ replace: jest.fn() }),
  useLocalSearchParams: () => ({ mode: 'register' }),
}));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ signUp: mockSignUp, signIn: mockSignIn }) }));

describe('Login register mode consent (NUTRI-034)', () => {
  beforeEach(() => jest.clearAllMocks());

  it('blocks sign-up until the privacy consent is ticked', async () => {
    render(<Login />);
    fireEvent.changeText(screen.getByLabelText('Correo electrónico'), 'a@b.c');
    fireEvent.changeText(screen.getByLabelText('Contraseña'), 'password123');

    expect(screen.getByRole('button', { name: 'Crear cuenta' })).toBeDisabled();
    expect(screen.getByRole('button', { name: 'Política de privacidad' })).toBeOnTheScreen();
    fireEvent(screen.getByLabelText('Contraseña'), 'submitEditing');
    expect(mockSignUp).not.toHaveBeenCalled();
    expect(await screen.findByText(/debes aceptar la política de privacidad/)).toBeOnTheScreen();
  });

  it('signs up once consent is given', async () => {
    render(<Login />);
    fireEvent.changeText(screen.getByLabelText('Correo electrónico'), 'a@b.c');
    fireEvent.changeText(screen.getByLabelText('Contraseña'), 'password123');
    fireEvent.press(screen.getByRole('checkbox', { name: /Acepto el tratamiento de mis datos/ }));
    fireEvent.press(screen.getByRole('button', { name: 'Crear cuenta' }));

    await waitFor(() => expect(mockSignUp).toHaveBeenCalledWith('a@b.c', 'password123', '', undefined));
  });
});
