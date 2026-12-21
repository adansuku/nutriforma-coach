import { fireEvent, render, screen } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import { Type } from '@/constants/theme';
import { IconButton } from './icon-button';

describe('IconButton', () => {
  it('is a named button without a badge when the count is 0', () => {
    const onPress = jest.fn();
    render(<IconButton icon="notifications-outline" label="Avisos" onPress={onPress} />);

    fireEvent.press(screen.getByRole('button', { name: 'Avisos' }));
    expect(onPress).toHaveBeenCalled();
    expect(screen.queryByTestId('icon-button-badge')).toBeNull();
    expect(screen.queryByText('Avisos')).toBeNull();
  });

  it('shows the count at 14 px, caps it at 99+ and speaks the given label', () => {
    const { rerender } = render(
      <IconButton icon="chatbubbles-outline" label="Mensajes" accessibilityLabel="Mensajes, 3 sin leer" count={3} onPress={() => {}} badgeTestID="badge" />,
    );
    expect(screen.getByRole('button', { name: 'Mensajes, 3 sin leer' })).toBeOnTheScreen();
    expect(StyleSheet.flatten(screen.getByText('3').props.style).fontSize).toBe(Type.badge.fontSize);

    rerender(<IconButton icon="chatbubbles-outline" label="Mensajes" count={120} onPress={() => {}} badgeTestID="badge" />);
    expect(screen.getByText('99+')).toBeOnTheScreen();
    expect(screen.getByTestId('badge')).toBeOnTheScreen();
  });

  it('can show its label as visible text', () => {
    render(<IconButton icon="notifications-outline" label="Avisos" showLabel onPress={() => {}} />);
    expect(screen.getByText('Avisos')).toBeOnTheScreen();
  });
});
