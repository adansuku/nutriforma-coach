import { Colors } from '@/constants/theme';

// Resolves the palette the app renders with. MVP 1 ships light only: the
// design doc fixes a white background and a single action green
// (docs/08-diseno/diseno-y-ux.md §Sistema visual claro), and `app.json` pins
// `userInterfaceStyle: "light"`. The `Colors.dark` map is kept so a future
// opt-in is a mapping exercise; nothing reads it today.
export function useColors() {
  return Colors.light;
}
