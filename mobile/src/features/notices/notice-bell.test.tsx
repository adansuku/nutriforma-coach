import { fireEvent, render, screen } from '@testing-library/react-native';
import { NoticeBell } from './notice-bell';

describe('NoticeBell', () => {
  it('announces the unread count and shows the badge', () => {
    const onPress = jest.fn();
    render(<NoticeBell unreadCount={3} onPress={onPress} />);

    fireEvent.press(screen.getByRole('button', { name: 'Avisos, 3 sin leer' }));
    expect(onPress).toHaveBeenCalled();
    expect(screen.getByText('3')).toBeOnTheScreen();
  });

  it('hides the badge with no unread and caps at 99+', () => {
    const { rerender } = render(<NoticeBell unreadCount={0} onPress={jest.fn()} />);
    expect(screen.getByRole('button', { name: 'Avisos' })).toBeOnTheScreen();
    expect(screen.queryByTestId('notice-badge')).toBeNull();

    rerender(<NoticeBell unreadCount={150} onPress={jest.fn()} />);
    expect(screen.getByText('99+')).toBeOnTheScreen();
  });

  it('shows its text next to the icon and the count in the badge (B9)', () => {
    render(<NoticeBell unreadCount={4} onPress={jest.fn()} />);
    expect(screen.getByText('Avisos')).toBeOnTheScreen();
    expect(screen.getByTestId('notice-badge')).toBeOnTheScreen();
  });
});
