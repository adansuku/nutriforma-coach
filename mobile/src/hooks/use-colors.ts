import { useColorScheme } from 'react-native';
import { Colors } from '@/constants/theme';

// Resolves the current theme colors, defaulting to light when the scheme is
// null/unspecified. Avoids indexing Colors with a possibly-undefined key.
export function useColors() {
  const scheme = useColorScheme();
  return Colors[scheme === 'dark' ? 'dark' : 'light'];
}
