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

export function TabBar({ state, navigation }: TabBarProps) {
  const insets = useSafeAreaInsets();
  const c = useColors();
  const activeKey = state.routes[state.index]?.key;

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
        const focused = route.key === activeKey;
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
              if (!focused && !event.defaultPrevented) {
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
