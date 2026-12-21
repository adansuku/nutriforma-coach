import { useState } from 'react';
import { StyleSheet, View } from 'react-native';
import { Field } from '@/components/ui/field';
import { IconButton } from '@/components/ui/icon-button';
import { Spacing, TouchTarget, Type } from '@/constants/theme';
import { t } from '@/i18n';

type Props = Omit<React.ComponentProps<typeof Field>, 'secureTextEntry'>;

// The Field's input is 56 px tall under its label: centre the 48 px toggle on it.
const INPUT_HEIGHT = 56;
const TOGGLE_OFFSET = Type.secondaryStrong.lineHeight + Spacing.one + (INPUT_HEIGHT - TouchTarget) / 2;

/**
 * Password field with a labelled show/hide toggle beside it (A17). The toggle
 * sits next to the input, not over it, so a long password never runs under it.
 */
export function PasswordField(props: Props) {
  const [visible, setVisible] = useState(false);

  return (
    <View style={styles.row}>
      <View style={styles.field}>
        <Field {...props} secureTextEntry={!visible} autoCapitalize="none" autoCorrect={false} />
      </View>
      <View style={styles.toggle}>
        <IconButton
          icon={visible ? 'eye-off-outline' : 'eye-outline'}
          label={visible ? t('auth.hidePassword') : t('auth.showPassword')}
          onPress={() => setVisible((value) => !value)}
        />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', alignItems: 'flex-start', gap: Spacing.two },
  field: { flex: 1 },
  toggle: { marginTop: TOGGLE_OFFSET },
});
