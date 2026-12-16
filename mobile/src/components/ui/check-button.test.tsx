import { fireEvent, render, screen } from '@testing-library/react-native';
import { CheckButton } from '@/components/ui/check-button';

describe('CheckButton', () => {
  it('exposes a checkbox with its label and state', async () => {
    render(<CheckButton checked label="Sentadilla" onPress={() => {}} />);

    // findBy lets the icon font settle inside act().
    expect(await screen.findByRole('checkbox', { name: 'Sentadilla' })).toBeChecked();
  });

  it('calls onPress when pending', () => {
    const onPress = jest.fn();
    render(<CheckButton checked={false} label="Remo" onPress={onPress} />);

    fireEvent.press(screen.getByRole('checkbox', { name: 'Remo' }));

    expect(onPress).toHaveBeenCalledTimes(1);
    expect(screen.getByRole('checkbox', { name: 'Remo' })).not.toBeChecked();
  });

  it('ignores presses while busy and reports it', () => {
    const onPress = jest.fn();
    render(<CheckButton checked={false} label="Remo" busy onPress={onPress} />);

    const check = screen.getByRole('checkbox', { name: 'Remo' });
    fireEvent.press(check);

    expect(onPress).not.toHaveBeenCalled();
    expect(check).toBeBusy();
  });
});
