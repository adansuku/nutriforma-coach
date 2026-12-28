import { fireEvent, render, screen } from '@testing-library/react-native';
import { MessagesButton } from './messages-button';

describe('MessagesButton', () => {
  it('announces the unread count and shows the badge', () => {
    const onPress = jest.fn();
    render(<MessagesButton unreadCount={2} onPress={onPress} />);
    fireEvent.press(screen.getByRole('button', { name: 'Mensajes con tu entrenador, 2 sin leer' }));
    expect(onPress).toHaveBeenCalled();
    expect(screen.getByText('2')).toBeOnTheScreen();
  });

  it('hides the badge with nothing unread', () => {
    render(<MessagesButton unreadCount={0} onPress={jest.fn()} />);
    expect(screen.getByRole('button', { name: 'Mensajes con tu entrenador' })).toBeOnTheScreen();
    expect(screen.queryByTestId('messages-badge')).toBeNull();
  });

  it('caps the badge at 99+ but speaks the exact count', () => {
    render(<MessagesButton unreadCount={120} onPress={jest.fn()} />);
    expect(screen.getByText('99+')).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Mensajes con tu entrenador, 120 sin leer' })).toBeOnTheScreen();
  });

  it('shows its text next to the icon and the count in the badge (B9)', () => {
    render(<MessagesButton unreadCount={4} onPress={jest.fn()} />);
    expect(screen.getByText('Mensajes')).toBeOnTheScreen();
    expect(screen.getByTestId('messages-badge')).toBeOnTheScreen();
  });
});
