import { useSyncExternalStore } from 'react';
import { useColorScheme as useRNColorScheme } from 'react-native';

// A store that never changes; it only exists to give useSyncExternalStore a
// client vs server snapshot so hydration is consistent.
const emptySubscribe = () => () => {};

/**
 * To support static rendering, this value is recalculated on the client. Before
 * hydration we return the server snapshot ('light'); once hydrated the real
 * scheme is used — via useSyncExternalStore, so no setState runs in an effect.
 */
export function useColorScheme() {
  const colorScheme = useRNColorScheme();
  const hasHydrated = useSyncExternalStore(
    emptySubscribe,
    () => true, // client snapshot
    () => false, // server snapshot
  );
  return hasHydrated ? colorScheme : 'light';
}
