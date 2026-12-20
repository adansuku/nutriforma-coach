import { fireEvent, render, screen } from '@testing-library/react-native';
import { Platform, StyleSheet } from 'react-native';
import { Colors } from '@/constants/theme';
import { Field } from './field';

const borderOf = (label: string) => StyleSheet.flatten(screen.getByLabelText(label).props.style).borderColor;

describe('Field', () => {
  it('labels the input and draws its own focus border (A25)', () => {
    const onFocus = jest.fn();
    const onBlur = jest.fn();
    render(<Field label="Email" onFocus={onFocus} onBlur={onBlur} />);

    expect(borderOf('Email')).toBe('transparent');
    fireEvent(screen.getByLabelText('Email'), 'focus');
    expect(borderOf('Email')).toBe(Colors.light.greenText);
    expect(onFocus).toHaveBeenCalled();
    fireEvent(screen.getByLabelText('Email'), 'blur');
    expect(borderOf('Email')).toBe('transparent');
    expect(onBlur).toHaveBeenCalled();
  });

  it('keeps the danger border while focused and announces the error', () => {
    render(<Field label="Peso" error="Escribe un número" />);

    fireEvent(screen.getByLabelText('Peso'), 'focus');
    expect(borderOf('Peso')).toBe(Colors.light.danger);
    expect(screen.getByRole('alert')).toHaveTextContent('Escribe un número');
  });

  it('removes the browser outline on web', () => {
    const original = Platform.OS;
    Object.defineProperty(Platform, 'OS', { value: 'web', configurable: true });
    render(<Field label="Nombre" />);
    expect(StyleSheet.flatten(screen.getByLabelText('Nombre').props.style).outlineWidth).toBe(0);
    Object.defineProperty(Platform, 'OS', { value: original, configurable: true });
  });
});
