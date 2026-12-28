import { fireEvent, render, screen } from '@testing-library/react-native';
import Login from '@/app/login';

const mockPush = jest.fn();
let mockParams: Record<string, string> = {};

jest.mock('expo-router', () => ({
  useRouter: () => ({ replace: jest.fn(), push: mockPush }),
  useLocalSearchParams: () => mockParams,
}));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ signIn: jest.fn(), signUp: jest.fn() }) }));

const link = () => screen.getByRole('button', { name: '¿Olvidaste tu contraseña?' });

describe('login link to password recovery (NUTRI-033)', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockParams = {};
  });

  it('carries the typed email', () => {
    render(<Login />);
    fireEvent.changeText(screen.getByLabelText('Correo electrónico'), ' ana@x.com ');
    fireEvent.press(link());

    expect(mockPush).toHaveBeenCalledWith({ pathname: '/forgot-password', params: { email: 'ana@x.com' } });
  });

  it('opens it empty when nothing was typed', () => {
    render(<Login />);
    fireEvent.press(link());

    expect(mockPush).toHaveBeenCalledWith({ pathname: '/forgot-password', params: {} });
  });

  it('keeps the client invitation', () => {
    mockParams = { code: 'k7px9qam' };
    render(<Login />);
    fireEvent.press(link());

    expect(mockPush).toHaveBeenCalledWith({ pathname: '/forgot-password', params: { code: 'K7PX9QAM' } });
  });

  it('is only there to sign in, not to register', () => {
    mockParams = { mode: 'register' };
    render(<Login />);
    expect(screen.queryByText('¿Olvidaste tu contraseña?')).toBeNull();

    fireEvent.press(screen.getByText('¿Ya tienes cuenta? Entra'));
    expect(link()).toBeOnTheScreen();
  });
});
