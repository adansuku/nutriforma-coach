import { fireEvent, render, screen } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import { Colors } from '@/constants/theme';
import { ConfirmBlock } from './confirm-block';

const props = {
  title: '¿Eliminar tu cuenta?',
  message: 'Se borran tus planes y tu historial.',
  confirmLabel: 'Eliminar',
};

describe('ConfirmBlock', () => {
  it('asks, confirms with the danger button and cancels', () => {
    const onConfirm = jest.fn();
    const onCancel = jest.fn();
    render(<ConfirmBlock {...props} onConfirm={onConfirm} onCancel={onCancel} />);

    expect(screen.getByLabelText('¿Eliminar tu cuenta?. Se borran tus planes y tu historial.')).toBeOnTheScreen();
    const confirm = screen.getByRole('button', { name: 'Eliminar' });
    expect(StyleSheet.flatten(confirm.props.style).backgroundColor).toBe(Colors.light.danger);
    fireEvent.press(confirm);
    fireEvent.press(screen.getByRole('button', { name: 'Cancelar' }));
    expect(onConfirm).toHaveBeenCalledTimes(1);
    expect(onCancel).toHaveBeenCalledTimes(1);
  });

  it('is busy while running: no second confirm, no cancel', () => {
    const onConfirm = jest.fn();
    const onCancel = jest.fn();
    render(<ConfirmBlock {...props} onConfirm={onConfirm} onCancel={onCancel} busy />);

    const confirm = screen.getByRole('button', { name: 'Eliminar' });
    expect(confirm).toBeBusy();
    fireEvent.press(confirm);
    fireEvent.press(screen.getByRole('button', { name: 'Cancelar' }));
    expect(onConfirm).not.toHaveBeenCalled();
    expect(onCancel).not.toHaveBeenCalled();
  });

  it('shows why the last attempt failed', () => {
    render(<ConfirmBlock {...props} onConfirm={() => {}} onCancel={() => {}} error="No pudimos eliminarla." cancelLabel="Mejor no" />);

    expect(screen.getByRole('alert')).toHaveProp('accessibilityLabel', 'No pudimos eliminarla.');
    expect(screen.getByRole('button', { name: 'Mejor no' })).toBeOnTheScreen();
  });
});
