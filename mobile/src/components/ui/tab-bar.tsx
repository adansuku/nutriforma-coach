import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Radius, Spacing, Type } from '@/constants/theme';
import { TabIcon, type TabName } from '@/components/ui/tab-icon';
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
const TABS: { name: TabName; label: string }[] = [
  { name: 'plan', label: 'Hoy' },
  { name: 'checkin', label: 'Check-in' },
  { name: 'progress', label: 'Progreso' },
  { name: 'profile', label: 'Perfil' },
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
      {TABS.map(({ name, label }) => {
        const route = state.routes.find((candidate) => candidate.name === name);
        if (!route) return null;
        const focused = route.key === activeKey;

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
              <Text style={[styles.label, { color: focused ? c.greenText : c.inkMuted }]}>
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
  pill: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    paddingHorizontal: Spacing.three,
    paddingVertical: Spacing.two,
    borderRadius: Radius.pill,
  },
  label: Type.label,
});
