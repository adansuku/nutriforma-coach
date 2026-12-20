import { fireEvent, render, screen } from '@testing-library/react-native';
import Login from '@/app/login';

const mockBack = jest.fn();
const mockReplace = jest.fn();
let mockCanGoBack = true;

jest.mock('expo-router', () => ({
  useRouter: () => ({ back: mockBack, replace: mockReplace, push: jest.fn(), canGoBack: () => mockCanGoBack }),
  useLocalSearchParams: () => ({}),
}));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ signIn: jest.fn(), signUp: jest.fn() }) }));
// Icons load their font asynchronously; irrelevant here and noisy under act().
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));

// A15: Acceso has a visible «back» to Bienvenida, not only the iOS gesture.
describe('login «back»', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCanGoBack = true;
  });

  it('goes back to where the user came from', () => {
    render(<Login />);

    fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));

    expect(mockBack).toHaveBeenCalledTimes(1);
    expect(mockReplace).not.toHaveBeenCalled();
  });

  it('falls back to Bienvenida when opened directly', () => {
    mockCanGoBack = false;
    render(<Login />);

    fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));

    expect(mockReplace).toHaveBeenCalledWith('/welcome');
  });
});
