import { fireEvent, render, screen } from '@testing-library/react-native';
import { ScrollView, StyleSheet } from 'react-native';
import { SafeAreaInsetsContext } from 'react-native-safe-area-context';
import Welcome from '@/app/welcome';
import { AuthMaxWidth, Spacing } from '@/constants/theme';

const mockPush = jest.fn();
let mockUser: Record<string, unknown> | null = null;

jest.mock('expo-router', () => {
  const { Text } = jest.requireActual('react-native');
  return {
    useRouter: () => ({ push: mockPush }),
    Redirect: ({ href }: { href: string }) => <Text>{`redirect:${href}`}</Text>,
  };
});
jest.mock('@/auth/context', () => ({ useAuth: () => ({ user: mockUser }) }));
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));

const insets = { top: 47, bottom: 34, left: 0, right: 0 };

describe('welcome', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockUser = null;
  });

  it('uses the shared brand mark and the same measure and margin as Acceso (A12, A13)', () => {
    render(<Welcome />);

    // The mark is decorative (hidden from screen readers) next to the title.
    expect(screen.getByText('N', { includeHiddenElements: true })).toBeOnTheScreen();
    expect(screen.getByRole('header', { name: 'Muévete, come y siéntete mejor.' })).toBeOnTheScreen();
    const style = StyleSheet.flatten(screen.UNSAFE_getByType(ScrollView).props.contentContainerStyle);
    expect(style).toMatchObject({ paddingHorizontal: Spacing.screen, maxWidth: AuthMaxWidth });
  });

  it('starts below the safe area instead of a fixed top padding (T8)', () => {
    render(
      <SafeAreaInsetsContext.Provider value={insets}>
        <Welcome />
      </SafeAreaInsetsContext.Provider>,
    );

    const style = StyleSheet.flatten(screen.UNSAFE_getByType(ScrollView).props.contentContainerStyle);
    expect(style.paddingTop).toBe(insets.top + Spacing.five);
  });

  it('leads to sign-up and to sign-in', () => {
    render(<Welcome />);

    fireEvent.press(screen.getByRole('button', { name: 'Empezar' }));
    expect(mockPush).toHaveBeenCalledWith({ pathname: '/login', params: { mode: 'register' } });
    fireEvent.press(screen.getByRole('button', { name: 'Ya tengo cuenta · Entrar' }));
    expect(mockPush).toHaveBeenCalledWith('/login');
  });

  it('sends a signed-in user to the app', () => {
    mockUser = { id: 'u1' };
    render(<Welcome />);

    expect(screen.getByText('redirect:/(app)/plan')).toBeOnTheScreen();
  });
});
