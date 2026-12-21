import React from 'react';
import { Text, View } from 'react-native';
import { render, fireEvent } from '@testing-library/react-native';
import * as Reanimated from 'react-native-reanimated';
import { Pressed } from '@/constants/theme';
import { Card } from './card';
import { Reveal } from './reveal';
import { keyboardFocus, pressableStyle, withPlatform } from './pressable-test-helpers';

describe('Card', () => {
  it('renders the title and children', () => {
    const { getByText } = render(
      <Card title="Resumen">
        <Text>Contenido</Text>
      </Card>,
    );
    expect(getByText('Resumen')).toBeTruthy();
    expect(getByText('Contenido')).toBeTruthy();
  });

  it('renders without a title', () => {
    const { getByText, queryByRole } = render(
      <Card>
        <Text>Solo contenido</Text>
      </Card>,
    );
    expect(getByText('Solo contenido')).toBeTruthy();
    expect(queryByRole('button')).toBeNull();
  });

  it('becomes an accessible, pressable button when onPress is given', () => {
    const onPress = jest.fn();
    const { getByRole } = render(
      <Card title="Entreno" onPress={onPress}>
        <Text>Detalle</Text>
      </Card>,
    );
    const card = getByRole('button', { name: 'Entreno' });
    fireEvent.press(card);
    expect(onPress).toHaveBeenCalledTimes(1);
  });

  it('announces its content through accessibilityLabel when pressable (B6)', () => {
    const { getByRole } = render(
      <Card title="Calorías" accessibilityLabel="Calorías, 934 de 2 233 kcal" onPress={() => {}}>
        <Text>934</Text>
      </Card>,
    );
    expect(getByRole('button', { name: 'Calorías, 934 de 2 233 kcal' })).toBeTruthy();
  });

  it('dims when pressed and shows a focus ring on web (T2, T7)', () => {
    withPlatform('web', () => {
      const { getByRole } = render(
        <Card title="Entreno" onPress={() => {}}>
          <Text>Detalle</Text>
        </Card>,
      );
      expect(pressableStyle(getByRole('button'), true).opacity).toBe(Pressed.opacity);
      keyboardFocus(getByRole('button'));
      expect(pressableStyle(getByRole('button'), false).outlineWidth).toBe(2);
    });
  });
});

describe('Reveal', () => {
  afterEach(() => jest.restoreAllMocks());

  it('fades its content in', () => {
    const { UNSAFE_getAllByType } = render(
      <Reveal>
        <Text>Hola</Text>
      </Reveal>,
    );
    // Animated.View is the outermost View (a plain View in the Jest mock).
    expect(UNSAFE_getAllByType(View)[0].props.entering).toBeDefined();
  });

  it('shows its content without animation under Reduce Motion', () => {
    jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
    const { UNSAFE_getAllByType, getByText } = render(
      <Reveal variant="slideUp">
        <Text>Hola</Text>
      </Reveal>,
    );
    expect(getByText('Hola')).toBeTruthy();
    expect(UNSAFE_getAllByType(View)[0].props.entering).toBeUndefined();
  });
});
