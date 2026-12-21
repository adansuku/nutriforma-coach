import { fireEvent, render, screen } from '@testing-library/react-native';
import { Checkbox } from './checkbox';

describe('Checkbox', () => {
  it('exposes checkbox role, label and state, and toggles from the whole row', () => {
    const onPress = jest.fn();
    const { rerender } = render(<Checkbox label="Acepto" checked={false} onPress={onPress} />);

    const box = screen.getByRole('checkbox', { name: 'Acepto' });
    expect(box).not.toBeChecked();
    fireEvent.press(box);
    expect(onPress).toHaveBeenCalledTimes(1);

    rerender(<Checkbox label="Acepto" checked onPress={onPress} />);
    expect(screen.getByRole('checkbox', { name: 'Acepto' })).toBeChecked();
  });

  it('does not fire when disabled', () => {
    const onPress = jest.fn();
    render(<Checkbox label="Acepto" checked={false} onPress={onPress} disabled />);

    fireEvent.press(screen.getByRole('checkbox', { name: 'Acepto' }));
    expect(onPress).not.toHaveBeenCalled();
    expect(screen.getByRole('checkbox', { name: 'Acepto' })).toBeDisabled();
  });
});
