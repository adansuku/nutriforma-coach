import { fireEvent, render, screen } from '@testing-library/react-native';
import { useState } from 'react';
import { Disabled, Pressed } from '@/constants/theme';
import { NumberStepper } from './number-stepper';
import { keyboardFocus, pressableStyle, touchHeight, withPlatform } from './pressable-test-helpers';

// The icon font loads asynchronously and would update after a test ends.
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));

function Weight({ initial, onChange, ...rest }: { initial: number | null; onChange?: (v: number | null) => void; min?: number; max?: number }) {
  const [value, setValue] = useState<number | null>(initial);
  return (
    <NumberStepper
      label="Peso"
      unit="kg"
      step={0.1}
      value={value}
      onChange={(next) => {
        setValue(next);
        onChange?.(next);
      }}
      {...rest}
    />
  );
}

const field = () => screen.getByLabelText('Peso, kg');

describe('NumberStepper', () => {
  it('keeps the same editable field while «81,5» is typed key by key (C2)', () => {
    const onChange = jest.fn();
    render(<Weight initial={63.9} onChange={onChange} />);
    const input = field();
    expect(input.props.value).toBe('63,9');

    ['8', '81', '81,', '81,5'].forEach((typed) => fireEvent.changeText(field(), typed));

    expect(field()).toBe(input);
    expect(field().props.value).toBe('81,5');
    expect(onChange.mock.calls.map(([value]) => value)).toEqual([8, 81, 81.5]);
  });

  it('accepts a dot and tidies to the comma on blur', () => {
    render(<Weight initial={null} />);
    fireEvent.changeText(field(), '70.2');
    fireEvent(field(), 'blur');
    expect(field().props.value).toBe('70,2');
  });

  it('nudges by the step with labelled −/+ buttons, within min and max', () => {
    const onChange = jest.fn();
    render(<Weight initial={81.5} max={81.6} onChange={onChange} />);

    fireEvent.press(screen.getByRole('button', { name: 'Sumar 0,1 kg' }));
    expect(onChange).toHaveBeenLastCalledWith(81.6);
    expect(field().props.value).toBe('81,6');
    expect(screen.getByRole('button', { name: 'Sumar 0,1 kg' })).toBeDisabled();

    fireEvent.press(screen.getByRole('button', { name: 'Restar 0,1 kg' }));
    expect(onChange).toHaveBeenLastCalledWith(81.5);
    expect(field().props.value).toBe('81,5');
  });

  it('disables −/+ while there is no number, and reports an empty field as null', () => {
    const onChange = jest.fn();
    render(<Weight initial={80} onChange={onChange} />);

    fireEvent.changeText(field(), '');
    expect(onChange).toHaveBeenLastCalledWith(null);
    expect(screen.getByRole('button', { name: 'Restar 0,1 kg' })).toBeDisabled();
    expect(screen.getByRole('button', { name: 'Sumar 0,1 kg' })).toBeDisabled();
  });

  it('has 48 px buttons whose pressed and disabled looks differ', () => {
    render(<Weight initial={80} min={80} />);
    const plus = screen.getByRole('button', { name: 'Sumar 0,1 kg' });
    const minus = screen.getByRole('button', { name: 'Restar 0,1 kg' });

    expect(touchHeight(plus)).toBeGreaterThanOrEqual(48);
    expect(pressableStyle(plus, false).width).toBeGreaterThanOrEqual(48);
    expect(pressableStyle(plus, true).opacity).toBe(Pressed.opacity);
    expect(minus).toBeDisabled();
    expect(pressableStyle(minus, false).opacity).toBe(Disabled.opacity);
  });

  it('announces an error and shows a focus ring on the buttons on web', () => {
    withPlatform('web', () => {
      render(<NumberStepper label="Peso" step={0.1} value={20} onChange={() => {}} error="Escribe un peso entre 30 y 300 kg." />);
      expect(screen.getByRole('alert')).toHaveTextContent('Escribe un peso entre 30 y 300 kg.');
      keyboardFocus(screen.getByRole('button', { name: 'Sumar 0,1' }));
      expect(pressableStyle(screen.getByRole('button', { name: 'Sumar 0,1' }), false).outlineWidth).toBe(2);
    });
  });
});
