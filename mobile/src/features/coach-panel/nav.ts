import type { Ionicons } from '@expo/vector-icons';
import type { Key } from '@/i18n';

// Coach panel navigation (NUTRI-050). Every panel route lives under /panel so
// it never clashes with the athlete app (`/`, `/coach`, `/progress`…).

export type PanelRoute =
  | '/panel'
  | '/panel/clients'
  | '/panel/calendar'
  | '/panel/library'
  | '/panel/blocks'
  | '/panel/messages'
  | '/panel/ai'
  | '/panel/settings';

export type NavItem = {
  key: string;
  href: PanelRoute;
  label: Key;
  icon: keyof typeof Ionicons.glyphMap;
};

export const NAV_ITEMS: NavItem[] = [
  { key: 'dashboard', href: '/panel', label: 'panel.nav.dashboard', icon: 'home-outline' },
  { key: 'clients', href: '/panel/clients', label: 'panel.nav.clients', icon: 'people-outline' },
  { key: 'calendar', href: '/panel/calendar', label: 'panel.nav.calendar', icon: 'calendar-outline' },
  { key: 'library', href: '/panel/library', label: 'panel.nav.library', icon: 'library-outline' },
  { key: 'blocks', href: '/panel/blocks', label: 'panel.nav.blocks', icon: 'layers-outline' },
  { key: 'messages', href: '/panel/messages', label: 'panel.nav.messages', icon: 'chatbubbles-outline' },
  { key: 'ai', href: '/panel/ai', label: 'panel.nav.ai', icon: 'sparkles-outline' },
  { key: 'settings', href: '/panel/settings', label: 'panel.nav.settings', icon: 'settings-outline' },
];

/** Inicio only matches itself; a section also matches its sub-routes (/panel/clients/<id>). */
export function isActive(pathname: string, href: PanelRoute): boolean {
  const path = pathname.replace(/\/+$/, '') || '/';
  if (href === '/panel') return path === '/panel';
  return path === href || path.startsWith(`${href}/`);
}

export type PanelLayout = 'wide' | 'compact' | 'narrow';

/**
 * ≥ 1024 px: fixed sidebar with labels; 768–1023 px: fixed icon rail;
 * < 768 px: top bar with a menu button that opens a drawer.
 */
export function layoutFor(width: number): PanelLayout {
  if (width >= 1024) return 'wide';
  if (width >= 768) return 'compact';
  return 'narrow';
}
