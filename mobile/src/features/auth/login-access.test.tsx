import { fireEvent, render, screen } from '@testing-library/react-native';
import { Text } from 'react-native';
import Login from '@/app/login';
import { TouchTarget } from '@/constants/theme';
import { DisclaimerGate } from '@/features/legal/disclaimer-gate';
import { PasswordField } from './password-field';

let mockParams: Record<string, string> = {};

jest.mock('expo-router', () => ({
  useRouter: () => ({ back: jest.fn(), replace: jest.fn(), push: jest.fn(), canGoBack: () => true }),
  useLocalSearchParams: () => mockParams,
}));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ signIn: jest.fn(), signUp: jest.fn() }) }));

// NUTRI-113: A14, A17 and A21.
describe('access screens (NUTRI-113)', () => {
  beforeEach(() => {
    mockParams = {};
  });

  it('greets neutrally and names the email field in full (A17)', () => {
    render(<Login />);

    expect(screen.getByText('Hola de nuevo')).toBeOnTheScreen();
    expect(screen.getByLabelText('Correo electrónico')).toBeOnTheScreen();
    expect(screen.queryByText(/Bienvenido/)).toBeNull();
    // The rule is only told when creating an account.
    expect(screen.queryByText('Mínimo 6 caracteres.')).toBeNull();
  });

  it('switches between sign-in and register with a real button (A14)', () => {
    render(<Login />);

    fireEvent.press(screen.getByRole('button', { name: '¿No tienes cuenta? Regístrate' }));
    expect(screen.getByText('Crea tu cuenta')).toBeOnTheScreen();
    // A17: the backend minimum (devise 6..128) is said before it fails.
    expect(screen.getByText('Mínimo 6 caracteres.')).toBeOnTheScreen();
    fireEvent.press(screen.getByRole('button', { name: '¿Ya tienes cuenta? Entra' }));
    expect(screen.getByText('Hola de nuevo')).toBeOnTheScreen();
  });

  it('shows and hides the password with a labelled toggle (A17)', () => {
    render(<PasswordField label="Contraseña" value="secret" onChangeText={() => {}} />);

    expect(screen.getByLabelText('Contraseña').props.secureTextEntry).toBe(true);
    fireEvent.press(screen.getByRole('button', { name: 'Mostrar contraseña' }));
    expect(screen.getByLabelText('Contraseña').props.secureTextEntry).toBe(false);
    fireEvent.press(screen.getByRole('button', { name: 'Ocultar contraseña' }));
    expect(screen.getByLabelText('Contraseña').props.secureTextEntry).toBe(true);
  });

  it('gives the password toggle a full touch target', () => {
    render(<PasswordField label="Contraseña" value="" onChangeText={() => {}} />);
    const toggle = screen.getByRole('button', { name: 'Mostrar contraseña' });

    expect(toggle).toHaveStyle({ minHeight: TouchTarget, minWidth: TouchTarget });
  });

  it('reads the disclaimer title before «Cerrar sesión» (A21)', () => {
    render(<DisclaimerGate onAccept={() => {}} action={<Text>Cerrar sesión</Text>} />);

    const texts = screen.UNSAFE_getAllByType(Text).map((node) => node.props.children);
    const title = texts.findIndex((child) => child === screen.getByRole('header').props.children);
    expect(title).toBeGreaterThanOrEqual(0);
    expect(texts.indexOf('Cerrar sesión')).toBeGreaterThan(title);
  });
});
