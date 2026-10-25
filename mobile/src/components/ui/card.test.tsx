import React from 'react';
import { Text } from 'react-native';
import { render, fireEvent } from '@testing-library/react-native';
import { Card } from './card';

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
});
