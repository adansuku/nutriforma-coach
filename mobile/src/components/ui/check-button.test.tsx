import { fireEvent, render, screen } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import * as Reanimated from 'react-native-reanimated';
import { CheckButton } from '@/components/ui/check-button';
import { Colors, Motion, Pressed } from '@/constants/theme';
import { hapticLight } from '@/lib/haptics';
import { pressableStyle, touchHeight } from './pressable-test-helpers';

jest.mock('@/lib/haptics', () => ({ hapticLight: jest.fn(), hapticSuccess: jest.fn() }));
// The icon font loads asynchronously and would update after a test ends.
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));

describe('CheckButton', () => {
  afterEach(() => jest.restoreAllMocks());
  beforeEach(() => jest.clearAllMocks());

  it('exposes a checkbox with its label and state', () => {
    render(<CheckButton checked label="Sentadilla" onPress={() => {}} />);
    expect(screen.getByRole('checkbox', { name: 'Sentadilla' })).toBeChecked();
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

  it('is a 48 px target with the shared pressed feedback', () => {
    render(<CheckButton checked={false} label="Remo" onPress={() => {}} />);
    const check = screen.getByRole('checkbox', { name: 'Remo' });

    expect(touchHeight(check)).toBeGreaterThanOrEqual(48);
    expect(pressableStyle(check, true).opacity).toBe(Pressed.opacity);
  });

  it('draws the pending ring with the 3:1 control token (B25)', () => {
    render(<CheckButton checked={false} label="Remo" onPress={() => {}} />);
    expect(StyleSheet.flatten(screen.getByTestId('check-circle').props.style).borderColor).toBe(Colors.light.control);
  });

  it('taps a light haptic when marking done, not when undoing', () => {
    const { rerender } = render(<CheckButton checked={false} label="Remo" onPress={() => {}} />);
    fireEvent.press(screen.getByRole('checkbox', { name: 'Remo' }));
    expect(hapticLight).toHaveBeenCalledTimes(1);

    rerender(<CheckButton checked label="Remo" onPress={() => {}} />);
    fireEvent.press(screen.getByRole('checkbox', { name: 'Remo' }));
    expect(hapticLight).toHaveBeenCalledTimes(1);
  });

  it('pops with the base motion token', () => {
    const timing = jest.spyOn(Reanimated, 'withTiming');
    render(<CheckButton checked={false} label="Remo" onPress={() => {}} />);
    fireEvent.press(screen.getByRole('checkbox', { name: 'Remo' }));

    expect(timing).toHaveBeenCalledWith(1, expect.objectContaining({ duration: Motion.base }));
  });

  it('does not animate under Reduce Motion, but still marks', () => {
    jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
    const timing = jest.spyOn(Reanimated, 'withTiming');
    const onPress = jest.fn();
    render(<CheckButton checked={false} label="Remo" onPress={onPress} />);
    fireEvent.press(screen.getByRole('checkbox', { name: 'Remo' }));

    expect(timing).not.toHaveBeenCalled();
    expect(onPress).toHaveBeenCalled();
  });
});
