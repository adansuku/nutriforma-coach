import React from 'react';
import { render, fireEvent } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import { ButtonHeight, Colors, Disabled, Pressed } from '@/constants/theme';
import { Button } from './button';
import { keyboardFocus, pressableStyle, withPlatform } from './pressable-test-helpers';

describe('Button', () => {
  it('renders the label and exposes an accessible button role', () => {
    const { getByRole } = render(<Button label="Continuar" onPress={() => {}} />);
    const button = getByRole('button', { name: 'Continuar' });
    expect(button).toBeTruthy();
  });

  it('calls onPress when tapped', () => {
    const onPress = jest.fn();
    const { getByRole } = render(<Button label="Continuar" onPress={onPress} />);
    fireEvent.press(getByRole('button', { name: 'Continuar' }));
    expect(onPress).toHaveBeenCalledTimes(1);
  });

  it('marks itself disabled and busy while loading, and does not fire onPress', () => {
    const onPress = jest.fn();
    const { getByRole } = render(<Button label="Guardar" onPress={onPress} loading />);
    const button = getByRole('button', { name: 'Guardar' });
    expect(button.props.accessibilityState).toMatchObject({ disabled: true, busy: true });
    fireEvent.press(button);
    expect(onPress).not.toHaveBeenCalled();
  });

  it('passes an optional hint to screen readers, and none by default', () => {
    const { getByRole, rerender } = render(
      <Button label="Abrir" onPress={() => {}} accessibilityHint="Se abre en el navegador" />,
    );
    expect(getByRole('button', { name: 'Abrir' }).props.accessibilityHint).toBe('Se abre en el navegador');

    rerender(<Button label="Abrir" onPress={() => {}} />);
    expect(getByRole('button', { name: 'Abrir' }).props.accessibilityHint).toBeUndefined();
  });

  it('paints the danger variant red with white text (NUTRI-112)', () => {
    const { getByRole, getByText } = render(<Button label="Eliminar" onPress={() => {}} variant="danger" />);
    expect(StyleSheet.flatten(getByRole('button', { name: 'Eliminar' }).props.style).backgroundColor).toBe(Colors.light.danger);
    expect(StyleSheet.flatten(getByText('Eliminar').props.style).color).toBe(Colors.light.background);
  });

  it('fills the tertiary variant with the background on a surface', () => {
    const { getByRole } = render(<Button label="Cancelar" onPress={() => {}} variant="tertiary" onSurface />);
    expect(StyleSheet.flatten(getByRole('button', { name: 'Cancelar' }).props.style).backgroundColor).toBe(
      Colors.light.background,
    );
  });

  it('renders all the variants without crashing', () => {
    (['primary', 'secondary', 'tertiary', 'danger'] as const).forEach((variant) => {
      const { getByRole } = render(
        <Button label={variant} onPress={() => {}} variant={variant} />,
      );
      expect(getByRole('button', { name: variant })).toBeTruthy();
    });
  });

  it('grows with large text instead of clipping: min height, no fixed height (A8, B27)', () => {
    const { getByRole, getByText } = render(<Button label="Siguiente: Rueda abdominal (intermedio)" onPress={() => {}} />);
    const style = pressableStyle(getByRole('button'), false);
    expect(style.minHeight).toBe(ButtonHeight);
    expect(style.minHeight).toBeGreaterThanOrEqual(44);
    expect(style.height).toBeUndefined();
    expect(getByText('Siguiente: Rueda abdominal (intermedio)').props.numberOfLines).toBeUndefined();
  });

  it('dims a pressed button less than a disabled one (A9)', () => {
    const { getByRole, rerender } = render(<Button label="Siguiente" onPress={() => {}} />);
    expect(pressableStyle(getByRole('button'), false).opacity).toBeUndefined();
    expect(pressableStyle(getByRole('button'), true).opacity).toBe(Pressed.opacity);

    rerender(<Button label="Siguiente" onPress={() => {}} disabled />);
    const button = getByRole('button', { name: 'Siguiente' });
    expect(button).toBeDisabled();
    expect(pressableStyle(button, false).opacity).toBe(Disabled.opacity);
    expect(pressableStyle(button, true).opacity).toBe(Disabled.opacity);
    expect(Disabled.opacity).not.toBe(Pressed.opacity);
  });

  it('draws an ink focus ring on web keyboard focus only (T7)', () => {
    withPlatform('web', () => {
      const { getByRole } = render(<Button label="Entrar" onPress={() => {}} />);
      expect(pressableStyle(getByRole('button'), false).outlineWidth).toBeUndefined();

      keyboardFocus(getByRole('button'));
      expect(pressableStyle(getByRole('button'), false)).toMatchObject({
        outlineWidth: 2,
        outlineStyle: 'solid',
        outlineColor: Colors.light.ink,
      });
    });
  });

  it('draws no ring on a phone, which has its own focus', () => {
    const { getByRole } = render(<Button label="Entrar" onPress={() => {}} />);
    keyboardFocus(getByRole('button'));
    expect(pressableStyle(getByRole('button'), false).outlineWidth).toBeUndefined();
  });
});
