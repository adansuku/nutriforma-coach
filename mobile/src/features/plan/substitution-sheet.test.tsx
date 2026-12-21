import { fireEvent, render, screen } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import * as Reanimated from 'react-native-reanimated';
import { AppMaxWidth, Colors } from '@/constants/theme';
import { SubstitutionSheet } from './substitution-sheet';

const alternatives = [
  { id: 'a1', title: 'Curl de bíceps con mancuernas alterno sentado en banco', subtitle: 'Mancuernas' },
  { id: 'a2', title: 'Curl de bíceps con mancuernas en banco inclinado', subtitle: 'Mancuernas' },
];

function renderSheet(props: Partial<React.ComponentProps<typeof SubstitutionSheet>> = {}) {
  const handlers = { onClose: jest.fn(), onConfirm: jest.fn() };
  render(
    <SubstitutionSheet
      visible
      title="Cambiar ejercicio"
      alternatives={alternatives}
      reasons={[{ value: 'equipment', label: 'No tengo material' }]}
      busy={false}
      error={null}
      {...handlers}
      {...props}
    />,
  );
  return handlers;
}

describe('SubstitutionSheet', () => {
  afterEach(() => jest.restoreAllMocks());

  it('is a Sheet: titled, on the overlay token, capped in width, closed by the «Cerrar» veil (B32, T5)', () => {
    const { onClose } = renderSheet({ alternatives: [] });

    expect(screen.getByRole('header', { name: 'Cambiar ejercicio' })).toBeOnTheScreen();
    expect(StyleSheet.flatten(screen.getByTestId('sheet-overlay').props.style).backgroundColor).toBe(
      Colors.light.overlay,
    );
    expect(StyleSheet.flatten(screen.getByTestId('sheet-panel').props.style)).toMatchObject({
      maxWidth: AppMaxWidth,
      alignSelf: 'center',
    });
    fireEvent.press(screen.getByRole('button', { name: 'Cerrar' }));
    expect(onClose).toHaveBeenCalledTimes(1);
  });

  it('says why «Confirmar cambio» is disabled until an alternative is picked', () => {
    const { onConfirm } = renderSheet();

    const confirm = screen.getByRole('button', { name: 'Confirmar cambio' });
    expect(confirm).toBeDisabled();
    expect(screen.getByText('Elige una alternativa para confirmar el cambio.')).toBeOnTheScreen();
    expect(confirm.props.accessibilityHint).toBe('Elige una alternativa para confirmar el cambio.');

    fireEvent.press(screen.getByRole('button', { name: /inclinado/ }));
    expect(screen.queryByText('Elige una alternativa para confirmar el cambio.')).toBeNull();
    fireEvent.press(screen.getByRole('button', { name: 'Confirmar cambio' }));
    expect(onConfirm).toHaveBeenCalledWith('a2', null);
  });

  it('marks the picked alternative with a check and the selected state, with room for long titles', () => {
    renderSheet();

    const first = screen.getByRole('button', { name: `${alternatives[0].title}. Mancuernas` });
    const second = screen.getByRole('button', { name: `${alternatives[1].title}. Mancuernas` });
    expect(first).not.toBeSelected();
    expect(screen.queryByTestId('alternative-selected')).toBeNull();
    // Three lines, so two similar names do not read the same (B32).
    expect(screen.getByText(alternatives[0].title).props.numberOfLines).toBe(3);

    fireEvent.press(second);
    expect(second).toBeSelected();
    expect(first).not.toBeSelected();
    expect(screen.getByTestId('alternative-selected')).toBeOnTheScreen();
  });

  it('does not ask to pick when the alternatives failed or there are none', () => {
    renderSheet({ alternatives: [] });
    expect(screen.getByText('No hay alternativas disponibles.')).toBeOnTheScreen();
    expect(screen.queryByText('Elige una alternativa para confirmar el cambio.')).toBeNull();
  });

  it('moves nothing under Reduce Motion', () => {
    jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
    renderSheet();
    expect(screen.getByTestId('sheet-overlay').props.entering).toBeUndefined();
    expect(screen.getByTestId('sheet-panel').props.entering).toBeUndefined();
  });
});
