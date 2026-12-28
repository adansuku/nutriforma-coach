import { fireEvent, render, screen } from '@testing-library/react-native';
import { Modal, StyleSheet, Text } from 'react-native';
import * as Reanimated from 'react-native-reanimated';
import { AppMaxWidth, Colors } from '@/constants/theme';
import { Sheet } from './sheet';

describe('Sheet', () => {
  afterEach(() => jest.restoreAllMocks());

  it('shows a titled, modal panel over a veil that closes it as a «Cerrar» button', () => {
    const onClose = jest.fn();
    render(
      <Sheet visible title="Registrar medida" onClose={onClose}>
        <Text>Contenido</Text>
      </Sheet>,
    );

    expect(screen.getByRole('header', { name: 'Registrar medida' })).toBeOnTheScreen();
    expect(screen.getByText('Contenido')).toBeOnTheScreen();
    expect(screen.getByTestId('sheet-root').props.accessibilityViewIsModal).toBe(true);

    fireEvent.press(screen.getByRole('button', { name: 'Cerrar' }));
    expect(onClose).toHaveBeenCalledTimes(1);
  });

  it('uses the overlay token, caps the panel width and lets the system back close it', () => {
    const onClose = jest.fn();
    render(
      <Sheet visible onClose={onClose}>
        <Text>Contenido</Text>
      </Sheet>,
    );

    expect(StyleSheet.flatten(screen.getByTestId('sheet-overlay').props.style).backgroundColor).toBe(Colors.light.overlay);
    expect(StyleSheet.flatten(screen.getByTestId('sheet-panel').props.style).maxWidth).toBe(AppMaxWidth);

    const modal = screen.UNSAFE_getByType(Modal);
    expect(modal.props.animationType).toBe('none');
    modal.props.onRequestClose();
    expect(onClose).toHaveBeenCalledTimes(1);
    fireEvent(screen.getByTestId('sheet-root'), 'accessibilityEscape');
    expect(onClose).toHaveBeenCalledTimes(2);
  });

  it('fades the veil and slides the panel in with motion allowed', () => {
    render(
      <Sheet visible onClose={() => {}}>
        <Text>Contenido</Text>
      </Sheet>,
    );
    expect(screen.getByTestId('sheet-overlay').props.entering).toBeDefined();
    expect(screen.getByTestId('sheet-panel').props.entering).toBeDefined();
  });

  it('moves nothing under Reduce Motion', () => {
    jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
    render(
      <Sheet visible onClose={() => {}}>
        <Text>Contenido</Text>
      </Sheet>,
    );
    expect(screen.getByTestId('sheet-overlay').props.entering).toBeUndefined();
    expect(screen.getByTestId('sheet-panel').props.entering).toBeUndefined();
    expect(screen.UNSAFE_getByType(Modal).props.animationType).toBe('none');
  });

  it('renders nothing while closed', () => {
    render(
      <Sheet visible={false} onClose={() => {}}>
        <Text>Contenido</Text>
      </Sheet>,
    );
    expect(screen.queryByText('Contenido')).toBeNull();
  });
});
