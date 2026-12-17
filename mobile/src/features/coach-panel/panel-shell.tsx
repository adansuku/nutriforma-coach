import { Ionicons } from '@expo/vector-icons';
import { usePathname, useRouter } from 'expo-router';
import { useEffect, useState } from 'react';
import { Platform, Pressable, ScrollView, StyleSheet, Text, View, useWindowDimensions } from 'react-native';
import Animated, { FadeIn, SlideInLeft, useReducedMotion } from 'react-native-reanimated';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useAuth } from '@/auth/context';
import { Brand, Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';
import { NAV_ITEMS, isActive, layoutFor, type PanelRoute } from './nav';
import { useCurrentOrganization } from './organization';

type SidebarProps = {
  pathname: string;
  compact?: boolean;
  onNavigate: (href: PanelRoute) => void;
  onSignOut: () => void;
  organizationName: string | null;
  fill?: boolean;
};

/** Brand, organization, sections and «Cerrar sesión». `compact` = icon rail. */
export function Sidebar({ pathname, compact, onNavigate, onSignOut, organizationName, fill }: SidebarProps) {
  const c = useColors();

  return (
    <View
      role="navigation"
      aria-label={t('panel.nav.label')}
      style={[
        styles.sidebar,
        compact ? styles.sidebarCompact : styles.sidebarWide,
        fill && styles.sidebarFill,
        { borderColor: c.border },
      ]}
    >
      <View style={[styles.brandRow, compact && styles.centered]}>
        <View style={styles.mark}>
          <Text style={styles.markText}>N</Text>
        </View>
        {compact ? null : (
          <View style={styles.brandText}>
            <Text style={[Type.bodyStrong, { color: c.ink }]}>{t('panel.brand')}</Text>
            {organizationName ? (
              <Text style={[Type.secondary, { color: c.inkMuted }]} numberOfLines={1}>
                {organizationName}
              </Text>
            ) : null}
          </View>
        )}
      </View>

      <ScrollView style={styles.itemsScroll} contentContainerStyle={styles.items}>
        {NAV_ITEMS.map((item) => {
          const active = isActive(pathname, item.href);
          const label = t(item.label);
          return (
            <Pressable
              key={item.key}
              onPress={() => onNavigate(item.href)}
              accessibilityRole="link"
              accessibilityLabel={label}
              accessibilityState={{ selected: active }}
              aria-current={active ? 'page' : undefined}
              testID={`panel-nav-${item.key}`}
              style={({ pressed, hovered }: { pressed: boolean; hovered?: boolean }) => [
                styles.item,
                compact && styles.centered,
                active
                  ? { backgroundColor: c.greenSoftStrong }
                  : (pressed || hovered) && { backgroundColor: c.surface },
              ]}
            >
              <Ionicons
                name={active ? (item.icon.replace('-outline', '') as typeof item.icon) : item.icon}
                size={22}
                color={active ? c.greenText : c.ink}
              />
              {compact ? null : (
                <Text style={[Type.bodyMedium, { color: active ? c.greenText : c.ink }]}>{label}</Text>
              )}
            </Pressable>
          );
        })}
      </ScrollView>

      <Pressable
        onPress={onSignOut}
        accessibilityRole="button"
        accessibilityLabel={t('panel.nav.signOut')}
        style={({ pressed, hovered }: { pressed: boolean; hovered?: boolean }) => [
          styles.item,
          compact && styles.centered,
          (pressed || hovered) && { backgroundColor: c.surface },
        ]}
      >
        <Ionicons name="log-out-outline" size={22} color={c.danger} />
        {compact ? null : <Text style={[Type.bodyMedium, { color: c.danger }]}>{t('panel.nav.signOut')}</Text>}
      </Pressable>
    </View>
  );
}

/**
 * Coach panel frame: fixed sidebar from 768 px (labels from 1024 px), top
 * bar + drawer below. Content renders in `children` (the router Slot).
 */
export function PanelShell({ children }: { children: React.ReactNode }) {
  const c = useColors();
  const router = useRouter();
  const pathname = usePathname();
  const { signOut } = useAuth();
  const organization = useCurrentOrganization();
  const { width } = useWindowDimensions();
  const insets = useSafeAreaInsets();
  const reduceMotion = useReducedMotion();
  const layout = layoutFor(width);
  const [drawerOpen, setDrawerOpen] = useState(false);
  const drawerVisible = drawerOpen && layout === 'narrow';

  // Escape closes the drawer on web (keyboard users).
  useEffect(() => {
    if (!drawerVisible || Platform.OS !== 'web' || typeof document === 'undefined') return;
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setDrawerOpen(false);
    };
    document.addEventListener('keydown', onKey);
    return () => document.removeEventListener('keydown', onKey);
  }, [drawerVisible]);

  const navigate = (href: PanelRoute) => {
    setDrawerOpen(false);
    router.navigate(href);
  };

  const doSignOut = async () => {
    setDrawerOpen(false);
    await signOut();
    router.replace('/login');
  };

  const sidebarProps = {
    pathname,
    onNavigate: navigate,
    onSignOut: doSignOut,
    organizationName: organization?.name ?? null,
  };

  if (layout !== 'narrow') {
    return (
      <View style={[styles.frame, { backgroundColor: c.background, paddingTop: insets.top }]}>
        <Sidebar {...sidebarProps} compact={layout === 'compact'} />
        <View style={styles.content}>{children}</View>
      </View>
    );
  }

  return (
    <View style={[styles.column, { backgroundColor: c.background, paddingTop: insets.top }]}>
      <View style={[styles.topBar, { borderColor: c.border }]}>
        <Pressable
          onPress={() => setDrawerOpen(true)}
          accessibilityRole="button"
          accessibilityLabel={t('panel.nav.openMenu')}
          accessibilityState={{ expanded: drawerVisible }}
          style={({ pressed }) => [styles.iconButton, pressed && { backgroundColor: c.surface }]}
        >
          <Ionicons name="menu" size={26} color={c.ink} />
        </Pressable>
        <View style={styles.mark}>
          <Text style={styles.markText}>N</Text>
        </View>
        <Text style={[Type.bodyStrong, styles.topTitle, { color: c.ink }]} numberOfLines={1}>
          {organization?.name ?? t('panel.brand')}
        </Text>
      </View>

      <View style={styles.content}>{children}</View>

      {drawerVisible ? (
        <View style={StyleSheet.absoluteFill} accessibilityViewIsModal>
          <Animated.View entering={reduceMotion ? undefined : FadeIn.duration(160)} style={StyleSheet.absoluteFill}>
            <Pressable
              style={[StyleSheet.absoluteFill, { backgroundColor: c.overlay }]}
              onPress={() => setDrawerOpen(false)}
              accessibilityRole="button"
              accessibilityLabel={t('panel.nav.closeMenu')}
            />
          </Animated.View>
          <Animated.View
            entering={reduceMotion ? undefined : SlideInLeft.duration(220)}
            style={[styles.drawer, { backgroundColor: c.background, paddingTop: insets.top }]}
          >
            <View style={styles.drawerHeader}>
              <Pressable
                onPress={() => setDrawerOpen(false)}
                accessibilityRole="button"
                accessibilityLabel={t('panel.nav.closeMenu')}
                style={({ pressed }) => [styles.iconButton, pressed && { backgroundColor: c.surface }]}
              >
                <Ionicons name="close" size={26} color={c.ink} />
              </Pressable>
            </View>
            <Sidebar {...sidebarProps} fill />
          </Animated.View>
        </View>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  frame: { flex: 1, flexDirection: 'row' },
  column: { flex: 1 },
  content: { flex: 1, minWidth: 0 },
  sidebar: { borderRightWidth: StyleSheet.hairlineWidth, paddingVertical: Spacing.four, gap: Spacing.four },
  sidebarWide: { width: 248, paddingHorizontal: Spacing.three },
  sidebarCompact: { width: 80, paddingHorizontal: Spacing.two },
  sidebarFill: { flex: 1, width: '100%', borderRightWidth: 0 },
  itemsScroll: { flex: 1 },
  brandRow: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two + Spacing.one, paddingHorizontal: Spacing.two },
  brandText: { flex: 1 },
  centered: { justifyContent: 'center', paddingHorizontal: 0 },
  mark: {
    width: 36,
    height: 36,
    borderRadius: Radius.sm,
    backgroundColor: Brand.green,
    alignItems: 'center',
    justifyContent: 'center',
  },
  markText: { ...Type.bodyStrong, color: Brand.onGreen },
  items: { gap: Spacing.one },
  item: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.three,
    minHeight: TouchTarget,
    paddingHorizontal: Spacing.three,
    borderRadius: Radius.md,
  },
  topBar: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    paddingHorizontal: Spacing.two,
    minHeight: 60,
    borderBottomWidth: StyleSheet.hairlineWidth,
  },
  topTitle: { flex: 1 },
  iconButton: {
    width: TouchTarget,
    height: TouchTarget,
    borderRadius: Radius.pill,
    alignItems: 'center',
    justifyContent: 'center',
  },
  drawer: { position: 'absolute', top: 0, bottom: 0, left: 0, width: 288, maxWidth: '85%' },
  drawerHeader: { flexDirection: 'row', justifyContent: 'flex-end', paddingHorizontal: Spacing.two, paddingTop: Spacing.two },
});
