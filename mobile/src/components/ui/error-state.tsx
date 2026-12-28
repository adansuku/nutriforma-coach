import { Ionicons } from '@expo/vector-icons';
import { StyleSheet, Text, View } from 'react-native';
import type { ErrorKind } from '@/api/client';
import { Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t, type Key } from '@/i18n';
import { Button } from './button';

type Props = {
  /** From `useResource().kind` or `errorKind(e)`; `offline` gets its own icon and text. */
  kind?: ErrorKind | null;
  /** Shows "Reintentar"; omit it only when there is nothing to retry. */
  onRetry?: () => void;
  /** A retry is in flight: the button shows a spinner. */
  retrying?: boolean;
  /** Overrides of the default text for the kind; keep them about what to do. */
  title?: string;
  message?: string;
};

type Copy = { icon: keyof typeof Ionicons.glyphMap; title: Key; body: Key };

const COPY: Record<'offline' | 'timeout' | 'server', Copy> = {
  offline: { icon: 'cloud-offline-outline', title: 'common.offlineTitle', body: 'common.offlineBody' },
  timeout: { icon: 'time-outline', title: 'common.timeoutTitle', body: 'common.timeoutBody' },
  server: { icon: 'alert-circle-outline', title: 'common.serverTitle', body: 'common.serverBody' },
};

// The one way a screen says its data did not load (NUTRI-112): icon, what to
// do and Reintentar. Offline and timeout read differently from a server
// failure so the user knows whether to check the connection or wait.
export function ErrorState({ kind, onRetry, retrying, title, message }: Props) {
  const c = useColors();
  const copy = COPY[kind === 'offline' || kind === 'timeout' ? kind : 'server'];
  const heading = title ?? t(copy.title);
  const body = message ?? t(copy.body);

  return (
    <View style={styles.wrap}>
      <View style={[styles.icon, { backgroundColor: c.surface }]}>
        <Ionicons name={copy.icon} size={32} color={c.inkMuted} />
      </View>
      <View accessible accessibilityRole="alert" accessibilityLabel={`${heading}. ${body}`} style={styles.copy}>
        <Text style={[styles.title, { color: c.ink }]}>{heading}</Text>
        <Text style={[styles.body, { color: c.inkMuted }]}>{body}</Text>
      </View>
      {onRetry ? <Button label={t('common.retry')} onPress={onRetry} loading={retrying} variant="secondary" /> : null}
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { alignItems: 'center', gap: Spacing.three, paddingVertical: Spacing.five, paddingHorizontal: Spacing.screen },
  icon: { width: 64, height: 64, borderRadius: 32, alignItems: 'center', justifyContent: 'center' },
  copy: { alignItems: 'center', gap: Spacing.two, maxWidth: 420 },
  title: { ...Type.subtitle, textAlign: 'center' },
  body: { ...Type.body, textAlign: 'center' },
});
