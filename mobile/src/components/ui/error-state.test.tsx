import { fireEvent, render, screen } from '@testing-library/react-native';
import { ErrorState } from './error-state';

describe('ErrorState', () => {
  it('says what to do for a server failure and retries', () => {
    const onRetry = jest.fn();
    render(<ErrorState kind="server" onRetry={onRetry} />);

    expect(screen.getByRole('alert')).toHaveProp('accessibilityLabel', expect.stringContaining('Inténtalo dentro de un rato'));
    fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));
    expect(onRetry).toHaveBeenCalledTimes(1);
  });

  it('has its own text for offline, distinct from the server one', () => {
    render(<ErrorState kind="offline" onRetry={() => {}} />);

    expect(screen.getByText('Sin conexión')).toBeOnTheScreen();
    expect(screen.getByText(/Comprueba tu conexión/)).toBeOnTheScreen();
    expect(screen.queryByText('No hemos podido cargar esto')).toBeNull();
  });

  it('treats a timeout as "wait" and an http or unknown kind as server', () => {
    const { rerender } = render(<ErrorState kind="timeout" />);
    expect(screen.getByText('Está tardando demasiado')).toBeOnTheScreen();

    rerender(<ErrorState kind="http" />);
    expect(screen.getByText('No hemos podido cargar esto')).toBeOnTheScreen();
    rerender(<ErrorState />);
    expect(screen.getByText('No hemos podido cargar esto')).toBeOnTheScreen();
  });

  it('accepts a custom title and message, and no button without onRetry', () => {
    render(<ErrorState title="No encontramos tu plan" message="Vuelve a Hoy." />);

    expect(screen.getByText('No encontramos tu plan')).toBeOnTheScreen();
    expect(screen.getByText('Vuelve a Hoy.')).toBeOnTheScreen();
    expect(screen.queryByRole('button')).toBeNull();
  });

  it('shows the retry as busy while retrying', () => {
    render(<ErrorState kind="server" onRetry={() => {}} retrying />);
    expect(screen.getByRole('button', { name: 'Reintentar' })).toBeBusy();
  });
});
