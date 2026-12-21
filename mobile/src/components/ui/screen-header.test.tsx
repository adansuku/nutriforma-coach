import { fireEvent, render, screen } from '@testing-library/react-native';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Pressed } from '@/constants/theme';
import { keyboardFocus, pressableStyle, touchHeight, withPlatform } from './pressable-test-helpers';

const mockBack = jest.fn();
const mockReplace = jest.fn();
let mockCanGoBack = true;
// The icon font loads asynchronously and would update after a test ends.
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));
jest.mock('expo-router', () => ({
  useRouter: () => ({ back: () => mockBack(), replace: mockReplace, canGoBack: () => mockCanGoBack }),
}));

describe('ScreenHeader', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCanGoBack = true;
  });

  it('goes to Perfil, or the given fallback, when there is no history', () => {
    mockCanGoBack = false;

    const { rerender } = render(<ScreenHeader title="Lesiones" />);
    fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));
    expect(mockReplace).toHaveBeenCalledWith('/(app)/profile');

    rerender(<ScreenHeader title="Entreno" fallback="/(app)/plan" />);
    fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));
    expect(mockReplace).toHaveBeenCalledWith('/(app)/plan');
    expect(mockBack).not.toHaveBeenCalled();
  });

  it('shows the title as a header', () => {
    render(<ScreenHeader title="Check-in" />);
    expect(screen.getByRole('header', { name: 'Check-in' })).toBeOnTheScreen();
  });

  it('calls the router back by default', () => {
    render(<ScreenHeader title="Check-in" />);
    fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));
    expect(mockBack).toHaveBeenCalled();
  });

  it('hides the back arrow on a root tab but keeps the title', () => {
    render(<ScreenHeader title="Perfil" showBack={false} />);
    expect(screen.getByRole('header', { name: 'Perfil' })).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Atrás' })).toBeNull();
  });

  it('pads the top safe area when a provider gives one', () => {
    const { SafeAreaInsetsContext } = jest.requireActual('react-native-safe-area-context');
    render(
      <SafeAreaInsetsContext.Provider value={{ top: 47, bottom: 0, left: 0, right: 0 }}>
        <ScreenHeader title="Lesiones" />
      </SafeAreaInsetsContext.Provider>,
    );
    const wrap = screen.getByRole('header', { name: 'Lesiones' }).parent?.parent;
    expect(wrap).toHaveStyle({ paddingTop: 47 + 8 });
  });

  it('honours a custom back handler', () => {
    const onBack = jest.fn();
    render(<ScreenHeader title="Check-in" onBack={onBack} />);
    fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));
    expect(onBack).toHaveBeenCalled();
  });

  it('lets a long title wrap to two lines instead of cutting it (T7)', async () => {
    render(<ScreenHeader title="Preferencias de avisos" />);
    expect((await screen.findByRole('header', { name: 'Preferencias de avisos' })).props.numberOfLines).toBe(2);
  });

  it('gives back a 48 px target, the shared pressed feedback and a web focus ring (T2, T7)', async () => {
    await withPlatform('web', async () => {
      render(<ScreenHeader title="Lesiones" />);
      const back = await screen.findByRole('button', { name: 'Atrás' });

      expect(touchHeight(back)).toBeGreaterThanOrEqual(48);
      expect(pressableStyle(back, false).width).toBeGreaterThanOrEqual(48);
      expect(pressableStyle(back, true).opacity).toBe(Pressed.opacity);
      keyboardFocus(back);
      expect(pressableStyle(screen.getByRole('button', { name: 'Atrás' }), false).outlineWidth).toBe(2);
    });
  });
});
