import { fireEvent, render, screen } from '@testing-library/react-native';
import { EmptyState } from './empty-state';

describe('EmptyState', () => {
  it('shows title and text, read as one element', () => {
    render(<EmptyState title="Aún no hay avisos" message="Te avisaremos aquí." />);

    expect(screen.getByText('Aún no hay avisos')).toBeOnTheScreen();
    expect(screen.getByLabelText('Aún no hay avisos. Te avisaremos aquí.')).toBeOnTheScreen();
    expect(screen.queryByRole('button')).toBeNull();
  });

  it('offers the optional action', () => {
    const onAction = jest.fn();
    render(<EmptyState title="Sin objetivo" icon="flag-outline" actionLabel="Crear objetivo" onAction={onAction} />);

    fireEvent.press(screen.getByRole('button', { name: 'Crear objetivo' }));
    expect(onAction).toHaveBeenCalled();
  });
});
