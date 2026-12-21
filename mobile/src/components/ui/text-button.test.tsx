import { fireEvent, render, screen } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import { Colors, Disabled, Pressed } from '@/constants/theme';
import { keyboardFocus, pressableStyle, touchHeight, withPlatform } from './pressable-test-helpers';
import { TextButton } from './text-button';

describe('TextButton', () => {
  it('is a named button that can carry a longer accessible name', () => {
    const onPress = jest.fn();
    render(<TextButton label="Cambiar" accessibilityLabel="Cambiar Sentadilla" onPress={onPress} />);

    fireEvent.press(screen.getByRole('button', { name: 'Cambiar Sentadilla' }));
    expect(onPress).toHaveBeenCalled();
  });

  it('is at least 44×44 even with a short word (T4)', () => {
    render(<TextButton label="Ver" onPress={() => {}} />);
    const button = screen.getByRole('button', { name: 'Ver' });

    expect(touchHeight(button)).toBeGreaterThanOrEqual(44);
    expect(pressableStyle(button, false).minWidth).toBeGreaterThanOrEqual(44);
  });

  it('dims when pressed and more when disabled, and reports disabled (T2, A9)', () => {
    const { rerender } = render(<TextButton label="Reenviar" onPress={() => {}} />);
    expect(pressableStyle(screen.getByRole('button'), true).opacity).toBe(Pressed.opacity);

    rerender(<TextButton label="Reenviar" onPress={() => {}} disabled />);
    expect(screen.getByRole('button', { name: 'Reenviar' })).toBeDisabled();
    expect(pressableStyle(screen.getByRole('button'), false).opacity).toBe(Disabled.opacity);
  });

  it('paints danger with the AA danger text (A41, A56)', () => {
    render(<TextButton label="Eliminar" tone="danger" onPress={() => {}} />);
    expect(StyleSheet.flatten(screen.getByText('Eliminar').props.style).color).toBe(Colors.light.dangerText);
  });

  it('shows a focus ring on web keyboard focus (T7)', () => {
    withPlatform('web', () => {
      render(<TextButton label="Regístrate" onPress={() => {}} />);
      keyboardFocus(screen.getByRole('button'));
      expect(pressableStyle(screen.getByRole('button'), false).outlineColor).toBe(Colors.light.ink);
    });
  });
});
