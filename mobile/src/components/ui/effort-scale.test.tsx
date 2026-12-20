import { fireEvent, render, screen } from '@testing-library/react-native';
import { EffortScale, effortWord } from './effort-scale';

describe('EffortScale', () => {
  it('offers ten radios, each read with its word, never a bare number', () => {
    render(<EffortScale value={null} onChange={() => {}} />);

    expect(screen.getAllByRole('radio')).toHaveLength(10);
    expect(screen.getByRole('radio', { name: '1 de 10, Muy suave' })).toBeOnTheScreen();
    expect(screen.getByRole('radio', { name: '6 de 10, Moderado' })).toBeOnTheScreen();
    expect(screen.getByRole('radio', { name: '10 de 10, Máximo' })).toBeOnTheScreen();
    expect(screen.getByText('Elige un número del 1 al 10')).toBeOnTheScreen();
  });

  it('reports the choice and marks the selected one', () => {
    const onChange = jest.fn();
    const { rerender } = render(<EffortScale value={null} onChange={onChange} />);

    fireEvent.press(screen.getByRole('radio', { name: '7 de 10, Duro' }));
    expect(onChange).toHaveBeenCalledWith(7);

    rerender(<EffortScale value={7} onChange={onChange} />);
    expect(screen.getByRole('radio', { name: '7 de 10, Duro' })).toBeSelected();
    expect(screen.getByRole('radio', { name: '8 de 10, Duro' })).not.toBeSelected();
    expect(screen.getByText('Has elegido 7 de 10: Duro')).toBeOnTheScreen();
  });

  it('maps every level to its band', () => {
    expect([1, 2, 3, 4, 5, 6, 7, 8, 9, 10].map(effortWord)).toEqual([
      'Muy suave', 'Muy suave', 'Suave', 'Suave', 'Moderado', 'Moderado', 'Duro', 'Duro', 'Máximo', 'Máximo',
    ]);
  });

  it('does not change when disabled', () => {
    const onChange = jest.fn();
    render(<EffortScale value={3} onChange={onChange} disabled />);
    fireEvent.press(screen.getByRole('radio', { name: '5 de 10, Moderado' }));
    expect(onChange).not.toHaveBeenCalled();
  });
});
