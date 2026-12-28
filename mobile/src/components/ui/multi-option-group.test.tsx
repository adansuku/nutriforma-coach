import React from 'react';
import { fireEvent, render, screen } from '@testing-library/react-native';
import { MultiOptionGroup } from './multi-option-group';

// Icons render as a plain view carrying their testID: the font loads
// asynchronously and would update after a test ends.
jest.mock('@expo/vector-icons', () => {
  const { createElement } = jest.requireActual('react');
  const { View } = jest.requireActual('react-native');
  return { Ionicons: ({ testID }: { testID?: string }) => createElement(View, { testID }) };
});

const options = [
  { value: 'huevo', label: 'Huevo' },
  { value: 'frutos_secos', label: 'Frutos secos' },
  { value: 'gluten', label: 'Gluten' },
];

describe('MultiOptionGroup', () => {
  it('renders every option as a checkbox with its checked state', () => {
    render(<MultiOptionGroup label="Alergias" options={options} values={['gluten']} onChange={jest.fn()} />);

    expect(screen.getByText('Alergias')).toBeOnTheScreen();
    expect(screen.getByRole('checkbox', { name: 'Gluten' })).toBeChecked();
    expect(screen.getByRole('checkbox', { name: 'Huevo' })).not.toBeChecked();
    expect(screen.getAllByRole('checkbox')).toHaveLength(3);
  });

  it('adds a value in the options order when a chip is pressed', () => {
    const onChange = jest.fn();
    render(<MultiOptionGroup label="Alergias" options={options} values={['gluten']} onChange={onChange} />);

    fireEvent.press(screen.getByRole('checkbox', { name: 'Huevo' }));

    expect(onChange).toHaveBeenCalledWith(['huevo', 'gluten']);
  });

  it('removes a value when a checked chip is pressed again', () => {
    const onChange = jest.fn();
    render(
      <MultiOptionGroup label="Alergias" options={options} values={['huevo', 'gluten']} onChange={onChange} />,
    );

    fireEvent.press(screen.getByRole('checkbox', { name: 'Huevo' }));

    expect(onChange).toHaveBeenCalledWith(['gluten']);
  });

  it('can hide the label when the screen already shows the question', () => {
    render(<MultiOptionGroup label="Alergias" options={options} values={[]} onChange={jest.fn()} hideLabel />);

    expect(screen.queryByText('Alergias')).toBeNull();
  });
});
