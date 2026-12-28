import { fireEvent, render, screen } from '@testing-library/react-native';
import Login from '@/app/login';
import { ApiError } from '@/api/client';
import { t } from '@/i18n';

const mockSignIn = jest.fn();
let mockParams: Record<string, string> = {};

jest.mock('expo-router', () => ({
  useRouter: () => ({ back: jest.fn(), replace: jest.fn(), push: jest.fn(), canGoBack: () => true }),
  useLocalSearchParams: () => mockParams,
}));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ signIn: mockSignIn, signUp: jest.fn() }) }));
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));

const signIn = () => {
  fireEvent.changeText(screen.getByLabelText('Correo electrónico'), 'ana@x.com');
  fireEvent.changeText(screen.getByLabelText('Contraseña'), 'secret123');
  fireEvent.press(screen.getByRole('button', { name: 'Entrar' }));
};

// NUTRI-112: a failed sign-in says what happened and what to do, as an alert
// next to the button (InlineNotice), never a generic «could not connect».
describe('login errors', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockParams = {};
  });

  it.each([
    ['offline', new ApiError(0, t('common.offlineError'), 'offline'), 'No hay conexión. Comprueba tu conexión a internet e inténtalo de nuevo.'],
    ['timeout', new ApiError(0, t('common.timeoutError'), 'timeout'), 'Está tardando demasiado. Inténtalo dentro de un rato.'],
    ['wrong password', new ApiError(401, 'Email o contraseña incorrectos.'), 'Email o contraseña incorrectos.'],
    ['an unexpected failure', new TypeError('boom'), 'Algo no ha ido bien por nuestra parte. Inténtalo dentro de un rato.'],
  ])('shows the message for %s', async (_case, error, message) => {
    mockSignIn.mockRejectedValueOnce(error);
    render(<Login />);
    signIn();

    expect(await screen.findByText(message)).toBeOnTheScreen();
    expect(screen.getByRole('alert')).toBeOnTheScreen();
  });

  it('uses the shared checkbox for the privacy consent (A18)', () => {
    mockParams = { mode: 'register' };
    render(<Login />);

    const box = screen.getByRole('checkbox', { name: t('login.consent') });
    expect(box).not.toBeChecked();
    fireEvent.press(box);
    expect(box).toBeChecked();
  });
});
