import { fireEvent, render, screen } from '@testing-library/react-native';
import { Switch } from 'react-native';
import { Colors, Disabled, Pressed } from '@/constants/theme';
import { keyboardFocus, pressableStyle, touchHeight, withPlatform } from './pressable-test-helpers';
import { SwitchControl, ToggleSwitch } from './switch-control';

// The props given to the RN Switch (the host view gets platform-specific ones).
const drawnSwitch = () => screen.UNSAFE_getByType(Switch);

describe('SwitchControl', () => {
  it('is one named switch with its state; pressing anywhere on it toggles (C22)', () => {
    const onValueChange = jest.fn();
    render(<SwitchControl label="Check-in, notificación" value={false} onValueChange={onValueChange} />);

    const control = screen.getByRole('switch', { name: 'Check-in, notificación' });
    expect(control).not.toBeChecked();
    fireEvent.press(control);
    expect(onValueChange).toHaveBeenCalledWith(true);
    // The drawn switch is not a second control for screen readers.
    expect(screen.getAllByRole('switch')).toHaveLength(1);
  });

  it('has a 48 px target, pressed and disabled feedback that differ (T4, A9)', () => {
    const { rerender } = render(<SwitchControl label="Email" value onValueChange={() => {}} />);
    const control = screen.getByRole('switch', { name: 'Email' });
    expect(touchHeight(control)).toBeGreaterThanOrEqual(48);
    expect(pressableStyle(control, false).minWidth).toBeGreaterThanOrEqual(48);
    expect(pressableStyle(control, true).opacity).toBe(Pressed.opacity);

    rerender(<SwitchControl label="Email" value onValueChange={() => {}} disabled />);
    expect(screen.getByRole('switch', { name: 'Email' })).toBeDisabled();
    expect(pressableStyle(screen.getByRole('switch'), true).opacity).toBe(Disabled.opacity);
  });

  it('toggles with Space and shows a focus ring on web (T7)', () => {
    withPlatform('web', () => {
      const onValueChange = jest.fn();
      render(<SwitchControl label="Email" value onValueChange={onValueChange} />);
      keyboardFocus(screen.getByRole('switch'));
      expect(pressableStyle(screen.getByRole('switch'), false).outlineWidth).toBe(2);
      fireEvent(screen.getByRole('switch'), 'keyDown', { key: ' ', preventDefault: () => {} });
      expect(onValueChange).toHaveBeenCalledWith(false);
    });
  });
});

describe('ToggleSwitch', () => {
  it('paints the off track with the 3:1 control token and a white thumb (A50)', () => {
    render(<ToggleSwitch value={false} />);
    const drawn = drawnSwitch();

    expect(drawn.props.trackColor).toEqual({ false: Colors.light.control, true: Colors.light.green });
    expect(drawn.props.thumbColor).toBe(Colors.light.background);
    expect(drawn.props.ios_backgroundColor).toBe(Colors.light.control);
  });

  it('on web sets the on-thumb colour and leaves the inner checkbox out of the tab order', () => {
    withPlatform('web', () => {
      render(<ToggleSwitch value />);
      expect(drawnSwitch().props.activeThumbColor).toBe(Colors.light.background);
      expect(drawnSwitch().props.disabled).toBe(true);
    });
  });
});
