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
});
