import React from 'react';
import { render, fireEvent } from '@testing-library/react-native';
import { Button } from './button';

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

  it('renders all three variants without crashing', () => {
    (['primary', 'secondary', 'tertiary'] as const).forEach((variant) => {
      const { getByRole } = render(
        <Button label={variant} onPress={() => {}} variant={variant} />,
      );
      expect(getByRole('button', { name: variant })).toBeTruthy();
    });
  });
});
