import React from 'react';
import { render, fireEvent } from '@testing-library/react-native';
import { Chip } from './chip';

describe('Chip', () => {
  it('renders as plain text when there is no onPress', () => {
    const { getByText, queryByRole } = render(<Chip label="Pollo" />);
    expect(getByText('Pollo')).toBeTruthy();
    expect(queryByRole('button')).toBeNull();
  });

  it('is an accessible, pressable button when onPress is given', () => {
    const onPress = jest.fn();
    const { getByRole } = render(<Chip label="Pollo" onPress={onPress} />);
    const chip = getByRole('button', { name: 'Pollo' });
    fireEvent.press(chip);
    expect(onPress).toHaveBeenCalledTimes(1);
  });

  it('exposes selected state through accessibilityState', () => {
    const { getByRole } = render(<Chip label="Pollo" selected onPress={() => {}} />);
    expect(getByRole('button', { name: 'Pollo' }).props.accessibilityState).toMatchObject({
      selected: true,
    });
  });

  it('does not fire onPress when disabled', () => {
    const onPress = jest.fn();
    const { getByRole } = render(<Chip label="Pollo" onPress={onPress} disabled />);
    fireEvent.press(getByRole('button', { name: 'Pollo' }));
    expect(onPress).not.toHaveBeenCalled();
  });

  it('renders the draft tone', () => {
    const { getByText } = render(<Chip label="Borrador IA" tone="draft" />);
    expect(getByText('Borrador IA')).toBeTruthy();
  });
});
