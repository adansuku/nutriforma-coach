import { fireEvent, render, screen } from '@testing-library/react-native';
import { StyleSheet, Switch } from 'react-native';
import { Colors } from '@/constants/theme';
import { SettingRow, SettingsSection } from './settings-section';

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
});
