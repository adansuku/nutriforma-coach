import { Ionicons } from '@expo/vector-icons';
import { useState } from 'react';
import {
  ActivityIndicator,
  Pressable,
  RefreshControl,
  ScrollView,
  StyleSheet,
  Text,
  View,
  useWindowDimensions,
} from 'react-native';
import type { ClientStatus } from '@/api/clients';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { Reveal } from '@/components/ui/reveal';
import { TextButton } from '@/components/ui/text-button';
import { Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';
import { initials } from './format';

// Building blocks shared by the coach panel screens (NUTRI-050).

/** Max width of a panel page: comfortable reading width on large screens. */
export const PAGE_MAX_WIDTH = 1120;

type PageProps = {
  title: string;
  subtitle?: string;
  actions?: React.ReactNode;
  top?: React.ReactNode;
  children: React.ReactNode;
  refreshing?: boolean;
  onRefresh?: () => void;
  maxWidth?: number;
};

/** Scrollable page with a header row (title + actions) and a centred column. */
export function PanelPage({ title, subtitle, actions, top, children, refreshing, onRefresh, maxWidth }: PageProps) {
  const c = useColors();
  const { width } = useWindowDimensions();
  const padding = width >= 768 ? Spacing.five : Spacing.three + Spacing.one;

  return (
    <ScrollView
      style={{ flex: 1, backgroundColor: c.background }}
      contentContainerStyle={[styles.page, { padding, maxWidth: maxWidth ?? PAGE_MAX_WIDTH }]}
      keyboardShouldPersistTaps="handled"
      refreshControl={
        onRefresh ? <RefreshControl refreshing={Boolean(refreshing)} onRefresh={onRefresh} tintColor={c.green} /> : undefined
      }
    >
      {top}
      <View style={styles.header}>
        <View style={styles.headerText}>
          <Text style={[styles.title, { color: c.ink }]} accessibilityRole="header">
            {title}
          </Text>
          {subtitle ? <Text style={[styles.subtitle, { color: c.inkMuted }]}>{subtitle}</Text> : null}
        </View>
        {actions ? <View style={styles.actions}>{actions}</View> : null}
      </View>
      {children}
    </ScrollView>
  );
}

export function CenteredSpinner() {
  const c = useColors();
  return (
    <View style={[styles.center, { backgroundColor: c.background }]}>
      <ActivityIndicator color={c.green} />
    </View>
  );
}

export function LoadError({ onRetry }: { onRetry: () => void }) {
  const c = useColors();
  return (
    <Card title={t('panel.loadErrorTitle')}>
      <Text style={[Type.body, { color: c.inkMuted }]} accessibilityRole="alert">
        {t('panel.loadErrorBody')}
      </Text>
      <View style={styles.inlineAction}>
        <Button label={t('panel.retry')} onPress={onRetry} />
      </View>
    </Card>
  );
}

export function NoOrganization() {
  const c = useColors();
  return (
    <Card title={t('panel.noOrganizationTitle')}>
      <Text style={[Type.body, { color: c.inkMuted }]}>{t('panel.noOrganizationBody')}</Text>
    </Card>
  );
}

export function SectionTitle({ children }: { children: string }) {
  const c = useColors();
  return (
    <Text style={[styles.sectionTitle, { color: c.ink }]} accessibilityRole="header">
      {children}
    </Text>
  );
}

/** Status pill of a client link. Colour is never the only signal: the label is always there. */
export function StatusBadge({ status, label }: { status: ClientStatus; label: string }) {
  const c = useColors();
  const palette = {
    active: { background: c.greenSoftStrong, text: c.greenText },
    invited: { background: c.draftChip, text: c.draftText },
    archived: { background: c.track, text: c.inkMuted },
  }[status];

  return (
    <View style={[styles.badge, { backgroundColor: palette.background }]}>
      <Text style={[styles.badgeText, { color: palette.text }]}>{label}</Text>
    </View>
  );
}

export function Avatar({ name, size = 40 }: { name: string; size?: number }) {
  const c = useColors();
  return (
    <View
      style={[styles.avatar, { width: size, height: size, borderRadius: size / 2, backgroundColor: c.greenSoft }]}
      importantForAccessibility="no-hide-descendants"
      accessibilityElementsHidden
    >
      <Text style={[Type.bodyStrong, { color: c.greenText }]}>{initials(name)}</Text>
    </View>
  );
}

type RowProps = {
  title: string;
  detail?: string;
  meta?: string;
  right?: React.ReactNode;
  leading?: React.ReactNode;
  onPress?: () => void;
  accessibilityLabel?: string;
};

/** List row; pressable rows get a chevron and keep the 48 px touch target. */
export function PanelRow({ title, detail, meta, right, leading, onPress, accessibilityLabel }: RowProps) {
  const c = useColors();
  const content = (
    <>
      {leading}
      <View style={styles.rowText}>
        <Text style={[Type.bodyStrong, { color: c.ink }]} numberOfLines={1}>
          {title}
        </Text>
        {detail ? (
          <Text style={[Type.secondary, { color: c.inkMuted }]} numberOfLines={2}>
            {detail}
          </Text>
        ) : null}
        {meta ? (
          <Text style={[Type.secondary, { color: c.inkMuted }]} numberOfLines={1}>
            {meta}
          </Text>
        ) : null}
      </View>
      {right}
      {onPress ? <Ionicons name="chevron-forward" size={18} color={c.inkMuted} /> : null}
    </>
  );

  if (!onPress) {
    return <View style={[styles.row, { borderColor: c.border }]}>{content}</View>;
  }

  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="link"
      accessibilityLabel={accessibilityLabel ?? title}
      style={({ pressed, hovered }: { pressed: boolean; hovered?: boolean }) => [
        styles.row,
        { borderColor: c.border },
        (pressed || hovered) && { backgroundColor: c.surface },
      ]}
    >
      {content}
    </Pressable>
  );
}

/** Read-only value the user can select and copy (no clipboard dependency). */
export function SelectableValue({ label, value, strong }: { label: string; value: string; strong?: boolean }) {
  const c = useColors();
  return (
    <View style={styles.selectable}>
      <Text style={[Type.label, { color: c.inkMuted }]}>{label}</Text>
      <Text
        selectable
        accessibilityLabel={`${label}: ${value}`}
        style={[
          strong ? styles.code : Type.body,
          styles.selectableValue,
          { color: c.ink, backgroundColor: c.background, borderColor: c.border },
        ]}
      >
        {value}
      </Text>
    </View>
  );
}

type ConfirmProps = {
  label: string;
  title: string;
  body: string;
  confirmLabel: string;
  onConfirm: () => void;
  busy?: boolean;
  error?: string | null;
  accessibilityLabel?: string;
};

/**
 * Destructive action behind an inline confirmation step (no native alert: it
 * does not exist on web and breaks the visual language).
 */
export function ConfirmAction({ label, title, body, confirmLabel, onConfirm, busy, error }: ConfirmProps) {
  const c = useColors();
  const [confirming, setConfirming] = useState(false);

  if (!confirming) {
    return (
      <View style={styles.inlineAction}>
        <TextButton label={label} tone="danger" onPress={() => setConfirming(true)} />
      </View>
    );
  }

  return (
    <Reveal style={[styles.confirm, { borderColor: c.border }]}>
      <Text style={[Type.bodyStrong, { color: c.ink }]} accessibilityRole="header">
        {title}
      </Text>
      <Text style={[Type.secondary, { color: c.inkMuted }]}>{body}</Text>
      {error ? (
        <Text style={[Type.secondaryStrong, { color: c.danger }]} accessibilityRole="alert" accessibilityLiveRegion="polite">
          {error}
        </Text>
      ) : null}
      <View style={styles.confirmButtons}>
        <Button label={confirmLabel} variant="secondary" onPress={onConfirm} loading={busy} />
        <TextButton label={t('common.cancel')} tone="muted" onPress={() => setConfirming(false)} disabled={busy} />
      </View>
    </Reveal>
  );
}

export function Notice({ children, tone = 'green' }: { children: string; tone?: 'green' | 'neutral' | 'danger' }) {
  const c = useColors();
  const palette = {
    green: { background: c.greenSoft, text: c.greenText },
    neutral: { background: c.surface, text: c.inkMuted },
    danger: { background: c.draftBg, text: c.danger },
  }[tone];
  return (
    <Reveal style={[styles.notice, { backgroundColor: palette.background }]}>
      <Text style={[Type.secondaryStrong, { color: palette.text }]} accessibilityLiveRegion="polite">
        {children}
      </Text>
    </Reveal>
  );
}

const styles = StyleSheet.create({
  page: { width: '100%', alignSelf: 'center', gap: Spacing.four, paddingBottom: Spacing.six },
  header: { flexDirection: 'row', flexWrap: 'wrap', alignItems: 'flex-end', gap: Spacing.three },
  headerText: { flexGrow: 1, flexShrink: 1, flexBasis: 240, gap: Spacing.one },
  title: Type.display,
  subtitle: Type.body,
  actions: { flexDirection: 'row', gap: Spacing.two, alignItems: 'center' },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  inlineAction: { flexDirection: 'row' },
  sectionTitle: Type.subtitle,
  badge: { paddingHorizontal: Spacing.two + Spacing.one, paddingVertical: Spacing.one, borderRadius: Radius.pill },
  badgeText: Type.label,
  avatar: { alignItems: 'center', justifyContent: 'center' },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.three,
    minHeight: TouchTarget + Spacing.three,
    paddingVertical: Spacing.two + Spacing.one,
    paddingHorizontal: Spacing.three,
    borderBottomWidth: StyleSheet.hairlineWidth,
    borderRadius: Radius.sm,
  },
  rowText: { flex: 1, gap: Spacing.half },
  selectable: { gap: Spacing.one },
  selectableValue: {
    borderWidth: 1,
    borderRadius: Radius.sm,
    paddingHorizontal: Spacing.three,
    paddingVertical: Spacing.two + Spacing.one,
  },
  code: { ...Type.subtitle, letterSpacing: 2 },
  confirm: { gap: Spacing.two, borderTopWidth: 1, paddingTop: Spacing.three },
  confirmButtons: { flexDirection: 'row', flexWrap: 'wrap', alignItems: 'center', gap: Spacing.two },
  notice: { borderRadius: Radius.md, padding: Spacing.three },
});
