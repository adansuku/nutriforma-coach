import { fireEvent, render, screen } from '@testing-library/react-native';
import { StyleSheet, Switch } from 'react-native';
import { Colors, Disabled, Pressed } from '@/constants/theme';
import { keyboardFocus, pressableStyle, withPlatform } from './pressable-test-helpers';
import { SettingRow, SettingsSection } from './settings-section';

// The icon font loads asynchronously and would update after a test ends.
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));

describe('SettingsSection and SettingRow', () => {
  it('titles the group as a header and makes the whole row pressable', () => {
    const onPress = jest.fn();
    render(
      <SettingsSection title="Tu cuenta">
        <SettingRow icon="person-outline" label="Editar perfil" detail="Nombre, deporte" onPress={onPress} />
        <SettingRow label="Versión" detail="1.0" />
      </SettingsSection>,
    );

    expect(screen.getByRole('header', { name: 'Tu cuenta' })).toBeOnTheScreen();
    fireEvent.press(screen.getByRole('button', { name: 'Editar perfil, Nombre, deporte' }));
    expect(onPress).toHaveBeenCalled();
    expect(screen.getByLabelText('Versión, 1.0')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: /Versión/ })).toBeNull();
  });

  it('is at least 56 px tall', () => {
    render(<SettingRow label="Avisos" onPress={() => {}} />);
    expect(StyleSheet.flatten(screen.getByRole('button', { name: 'Avisos' }).props.style).minHeight).toBeGreaterThanOrEqual(56);
  });

  it('paints the danger variant with the AA danger text', () => {
    render(<SettingRow label="Eliminar cuenta" variant="danger" onPress={() => {}} />);
    expect(StyleSheet.flatten(screen.getByText('Eliminar cuenta').props.style).color).toBe(Colors.light.dangerText);
  });

  it('marks a row that leaves the app as a link with a hint', () => {
    render(<SettingRow label="Aviso legal" external onPress={() => {}} />);

    const link = screen.getByRole('link', { name: 'Aviso legal' });
    expect(link).toHaveProp('accessibilityHint', 'Se abre fuera de la app');
  });

  it('works as a switch row: one control with role and state', () => {
    const onPress = jest.fn();
    render(
      <SettingRow
        label="Recordatorio del check-in"
        onPress={onPress}
        accessibilityRole="switch"
        accessibilityState={{ checked: true }}
        trailing={<Switch value onValueChange={onPress} />}
      />,
    );

    const row = screen.getByRole('switch', { name: 'Recordatorio del check-in' });
    expect(row).toBeChecked();
    fireEvent.press(row);
    expect(onPress).toHaveBeenCalledTimes(1);
  });

  it('becomes a switch row with `checked`: whole row toggles, token switch at the end (A50, A52, C22)', () => {
    const onPress = jest.fn();
    render(<SettingRow label="Recordatorio del check-in" checked={false} onPress={onPress} />);

    const row = screen.getByRole('switch', { name: 'Recordatorio del check-in' });
    expect(row).not.toBeChecked();
    expect(StyleSheet.flatten(pressableStyle(row, false)).minHeight).toBeGreaterThanOrEqual(56);
    fireEvent.press(row);
    expect(onPress).toHaveBeenCalledTimes(1);

    const drawn = screen.getByTestId('toggle-switch', { includeHiddenElements: true });
    expect(drawn.props.value).toBe(false);
  });

  it('dims when pressed and more when disabled, which also blocks the press (A9)', () => {
    const onPress = jest.fn();
    const { rerender } = render(<SettingRow label="Avisos" onPress={onPress} />);
    expect(pressableStyle(screen.getByRole('button'), true).opacity).toBe(Pressed.opacity);

    rerender(<SettingRow label="Avisos" onPress={onPress} disabled />);
    const row = screen.getByRole('button', { name: 'Avisos' });
    expect(row).toBeDisabled();
    expect(pressableStyle(row, false).opacity).toBe(Disabled.opacity);
    fireEvent.press(row);
    expect(onPress).not.toHaveBeenCalled();
  });

  it('draws the focus ring inside the row on web, and Space toggles a switch row (T7)', () => {
    withPlatform('web', () => {
      const onPress = jest.fn();
      render(<SettingRow label="Recordatorio" checked onPress={onPress} />);
      const row = screen.getByRole('switch', { name: 'Recordatorio' });

      keyboardFocus(row);
      expect(pressableStyle(screen.getByRole('switch'), false)).toMatchObject({ outlineWidth: 2, outlineOffset: -2 });
      fireEvent(screen.getByRole('switch'), 'keyDown', { key: ' ', preventDefault: () => {} });
      expect(onPress).toHaveBeenCalledTimes(1);
    });
  });
});
