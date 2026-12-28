import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Radius, Spacing, Type } from '@/constants/theme';
import { TabIcon, type TabName } from '@/components/ui/tab-icon';
import { t, type Key } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// Minimal shape of the props expo-router passes to a custom `tabBar`, so this
// file does not depend on @react-navigation internals.
type TabBarProps = {
  state: {
    index: number;
    routes: { key: string; name: string }[];
  };
  navigation: {
    navigate: (name: string) => void;
    emit: (event: { type: 'tabPress'; target: string; canPreventDefault: true }) => {
      defaultPrevented: boolean;
    };
  };
};

// Fixed set and order of the four visible tabs. Routes registered with
// `href: null` still exist in the navigator state, so the custom bar must
// render from this list instead of mapping `state.routes`.
const TABS: { name: TabName; label: Key }[] = [
  { name: 'plan', label: 'tab.today' },
  { name: 'checkin', label: 'tab.checkin' },
  { name: 'progress', label: 'tab.progress' },
  { name: 'profile', label: 'tab.profile' },
];

// Hidden routes (`href: null`) and the visible tab they hang from, so the bar
// still says «where am I» on a secondary screen (NUTRI-111, A1, B17).
const PARENT_TAB: Record<string, TabName> = {
  'edit-profile': 'profile',
  injuries: 'profile',
  goal: 'profile',
  'meal-times': 'profile',
  coach: 'profile',
  'notification-preferences': 'profile',
  legal: 'profile',
  privacy: 'profile',
  messages: 'plan',
  notices: 'plan',
  'training/[id]': 'plan',
  'nutrition/[id]': 'plan',
  'exercise/[id]': 'plan',
  'recipe/[id]': 'plan',
};

/** The visible tab a route belongs to: itself if it is a tab, else its parent. */
export function tabOf(routeName: string | undefined): TabName | undefined {
  if (!routeName) return undefined;
  if (TABS.some((tab) => tab.name === routeName)) return routeName as TabName;
  return PARENT_TAB[routeName];
}

export function TabBar({ state, navigation }: TabBarProps) {
  const insets = useSafeAreaInsets();
  const c = useColors();
  const active = state.routes[state.index];
  const activeTab = tabOf(active?.name);

  return (
    <View
      style={[
        styles.bar,
        { backgroundColor: c.background, borderTopColor: c.border, paddingBottom: Math.max(insets.bottom, Spacing.two) },
      ]}
    >
      {TABS.map(({ name, label: labelKey }) => {
        const route = state.routes.find((candidate) => candidate.name === name);
        if (!route) return null;
        // Marked when it is the current tab or the parent of the hidden route.
        const focused = name === activeTab;
        // On a hidden child the marked parent is not the current route yet:
        // pressing it must take the user there (not be a no-op).
        const onIt = route.key === active?.key;
        const label = t(labelKey);

        return (
          <Pressable
            key={name}
            onPress={() => {
              const event = navigation.emit({
                type: 'tabPress',
                target: route.key,
                canPreventDefault: true,
              });
              if (!onIt && !event.defaultPrevented) {
                navigation.navigate(route.name);
              }
            }}
            accessibilityRole="tab"
            accessibilityLabel={label}
            accessibilityState={{ selected: focused }}
            style={styles.item}
          >
            <View style={[styles.pill, focused && { backgroundColor: c.greenSoft }]}>
              <TabIcon name={name} color={focused ? c.greenText : c.inkMuted} size={22} />
              <Text numberOfLines={1} style={[styles.label, { color: focused ? c.greenText : c.inkMuted }]}>
                {label}
              </Text>
            </View>
          </Pressable>
        );
      })}
    </View>
  );
}

const styles = StyleSheet.create({
  bar: {
    flexDirection: 'row',
    borderTopWidth: 1,
    paddingTop: Spacing.two,
    paddingHorizontal: Spacing.two,
  },
  item: { flex: 1, alignItems: 'center', minHeight: 48, justifyContent: 'center' },
  // Icon above label: four side-by-side pairs do not fit on a phone.
  pill: {
    alignItems: 'center',
    minWidth: 72,
    maxWidth: '100%',
    gap: Spacing.half,
    paddingHorizontal: Spacing.one,
    paddingVertical: Spacing.one,
    borderRadius: Radius.pill,
  },
  label: Type.label,
});
