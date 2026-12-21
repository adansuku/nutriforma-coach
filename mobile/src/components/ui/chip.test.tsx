import React from 'react';
import { render, fireEvent } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import { Disabled, Pressed } from '@/constants/theme';
import { Chip } from './chip';
import { keyboardFocus, pressableStyle, touchHeight, withPlatform } from './pressable-test-helpers';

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

  it('is at least 48 px tall when pressable, and stays compact as a label (C3, T4)', () => {
    const { getByRole, getByText, rerender } = render(<Chip label="3" onPress={() => {}} />);
    expect(touchHeight(getByRole('button', { name: '3' }))).toBeGreaterThanOrEqual(48);
    expect(pressableStyle(getByRole('button'), false).minWidth).toBeGreaterThanOrEqual(48);

    rerender(<Chip label="Microbiota" />);
    expect(StyleSheet.flatten(getByText('Microbiota').parent?.props.style).minHeight).toBeUndefined();
  });

  it('dims when pressed and much more when disabled (T2, A9)', () => {
    const { getByRole, rerender } = render(<Chip label="4 semanas" onPress={() => {}} />);
    expect(pressableStyle(getByRole('button'), true).opacity).toBe(Pressed.opacity);

    rerender(<Chip label="4 semanas" onPress={() => {}} disabled />);
    expect(pressableStyle(getByRole('button'), true).opacity).toBe(Disabled.opacity);
  });

  it('shows a focus ring on web keyboard focus (T7)', () => {
    withPlatform('web', () => {
      const { getByRole } = render(<Chip label="8 semanas" onPress={() => {}} />);
      keyboardFocus(getByRole('button'));
      expect(pressableStyle(getByRole('button'), false).outlineWidth).toBe(2);
    });
  });
});
