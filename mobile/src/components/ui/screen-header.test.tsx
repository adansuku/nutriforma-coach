import { fireEvent, render, screen } from '@testing-library/react-native';
import { ScreenHeader } from '@/components/ui/screen-header';

const mockBack = jest.fn();
jest.mock('expo-router', () => ({
  useRouter: () => ({ back: () => mockBack() }),
}));

describe('ScreenHeader', () => {
  it('shows the title as a header', () => {
    render(<ScreenHeader title="Check-in" />);
    expect(screen.getByRole('header', { name: 'Check-in' })).toBeOnTheScreen();
  });

  it('calls the router back by default', () => {
    render(<ScreenHeader title="Check-in" />);
    fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));
    expect(mockBack).toHaveBeenCalled();
  });

  it('honours a custom back handler', () => {
    const onBack = jest.fn();
    render(<ScreenHeader title="Check-in" onBack={onBack} />);
    fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));
    expect(onBack).toHaveBeenCalled();
  });
});
