import { Platform, Pressable, StyleSheet, Switch, View } from 'react-native';
import { Disabled, Pressed, Radius, Spacing, TouchTarget } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { useFocusRing } from './focus-ring';

type ToggleProps = { value: boolean };

/**
 * The drawn switch inside a switch row or cell (NUTRI-113, A50, C22). It only
 * shows the state: the pressable around it is the one control, with the role,
 * the label and the whole-row hit area. So this one ignores touches and is
 * hidden from screen readers, and on web its inner checkbox is disabled so it
 * is not a second tab stop and a click never toggles twice.
 *
 * Token colours: the off track is `control` (3:1 on background and surface,
 * the default `track` was 1.1:1), the thumb is always white (no default teal
 * on web), iOS paints the off background with the same token.
 */
export function ToggleSwitch({ value }: ToggleProps) {
  const c = useColors();
  const web = Platform.OS === 'web';
  // react-native-web only: the thumb colour when on (its default is teal).
  const webColors = web ? { activeThumbColor: c.background, activeTrackColor: c.green } : null;

  return (
    <View style={styles.passThrough} accessibilityElementsHidden importantForAccessibility="no-hide-descendants">
      <Switch
        testID="toggle-switch"
        value={value}
        disabled={web}
        trackColor={{ false: c.control, true: c.green }}
        thumbColor={c.background}
        ios_backgroundColor={c.control}
        style={web ? styles.web : undefined}
        {...webColors}
      />
    </View>
  );
}

type WebKeyEvent = { key?: string; nativeEvent?: { key?: string }; preventDefault?: () => void };

/**
 * On web a pressable reacts to Enter only; a switch also toggles with Space,
 * as a native checkbox does. Spread on the Pressable that owns the switch.
 */
export function switchKeyProps(toggle: () => void) {
  if (Platform.OS !== 'web') return null;
  return {
    onKeyDown: (event: WebKeyEvent) => {
      const key = event.key ?? event.nativeEvent?.key;
      if (key === ' ' || key === 'Spacebar') {
        event.preventDefault?.();
        toggle();
      }
    },
  };
}

type ControlProps = {
  /** What the switch turns on or off; the accessible name. */
  label: string;
  value: boolean;
  onValueChange: (next: boolean) => void;
  disabled?: boolean;
};

/**
 * A standalone switch with its own 48 px target, for rows that hold more than
 * one switch (one per channel in notification preferences). A row with a
 * single switch is a `SettingRow` with `checked`, the whole row toggling.
 */
export function SwitchControl({ label, value, onValueChange, disabled }: ControlProps) {
  const focus = useFocusRing();
  const toggle = () => onValueChange(!value);

  return (
    <Pressable
      onPress={toggle}
      disabled={disabled}
      accessibilityRole="switch"
      accessibilityLabel={label}
      accessibilityState={{ checked: value, disabled: Boolean(disabled) }}
      onFocus={focus.onFocus}
      onBlur={focus.onBlur}
      {...switchKeyProps(toggle)}
      style={({ pressed }) => [styles.cell, disabled ? styles.disabled : pressed && styles.pressed, focus.ring]}
    >
      <ToggleSwitch value={value} />
    </Pressable>
  );
}

const styles = StyleSheet.create({
  passThrough: { pointerEvents: 'none' },
  // Web switches default to 20 px; 28 px tall (56 wide) reads like a phone's.
  web: { height: 28 },
  cell: {
    minWidth: TouchTarget,
    minHeight: TouchTarget,
    paddingHorizontal: Spacing.one,
    alignItems: 'center',
    justifyContent: 'center',
    borderRadius: Radius.pill,
  },
  pressed: Pressed,
  disabled: Disabled,
});
