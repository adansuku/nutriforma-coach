import { useContext } from 'react';
import { SafeAreaInsetsContext } from 'react-native-safe-area-context';

// Top safe-area inset (status bar, notch, island). 0 without a provider, so
// screens render in unit tests without wrapping them (NUTRI-111).
export function useTopInset(): number {
  return useContext(SafeAreaInsetsContext)?.top ?? 0;
}
