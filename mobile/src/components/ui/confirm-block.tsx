import { StyleSheet, Text, View } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';
import { Button } from './button';
import { InlineNotice } from './inline-notice';
import { Reveal } from './reveal';

type Props = {
  /** The question, naming what is lost ("¿Eliminar tu cuenta?"). */
  title: string;
  /** Consequences in plain words. */
  message?: string;
  /** The destructive verb ("Eliminar"). */
  confirmLabel: string;
  onConfirm: () => void;
  onCancel: () => void;
  cancelLabel?: string;
  /** The action is running: confirm shows a spinner, cancel is disabled. */
  busy?: boolean;
  /** Why the last attempt failed; shown as a danger notice above the buttons. */
  error?: string | null;
};

// The one way to confirm a destructive action (NUTRI-112, A44/A55): appears
// in place under the entry point (Reveal), says what happens and offers a
// danger confirm plus a tertiary cancel, stacked full width.
export function ConfirmBlock({ title, message, confirmLabel, onConfirm, onCancel, cancelLabel, busy, error }: Props) {
  const c = useColors();

  return (
    <Reveal>
      <View style={[styles.block, { backgroundColor: c.surface }]}>
        <View accessible accessibilityLiveRegion="polite" accessibilityLabel={message ? `${title}. ${message}` : title} style={styles.copy}>
          <Text style={[styles.title, { color: c.ink }]}>{title}</Text>
          {message ? <Text style={[styles.message, { color: c.inkMuted }]}>{message}</Text> : null}
        </View>
        {error ? <InlineNotice tone="danger" message={error} /> : null}
        <Button label={confirmLabel} onPress={onConfirm} variant="danger" loading={busy} fullWidth />
        <Button
          label={cancelLabel ?? t('common.cancel')}
          onPress={onCancel}
          variant="tertiary"
          onSurface
          disabled={busy}
          fullWidth
        />
      </View>
    </Reveal>
  );
}

const styles = StyleSheet.create({
  block: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.three },
  copy: { gap: Spacing.one },
  title: Type.bodyStrong,
  message: Type.body,
});
