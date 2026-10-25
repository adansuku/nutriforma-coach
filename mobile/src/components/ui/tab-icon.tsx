import { Ionicons } from '@expo/vector-icons';

export type TabName = 'plan' | 'checkin' | 'progress' | 'profile';

const ICONS: Record<TabName, keyof typeof Ionicons.glyphMap> = {
  plan: 'today-outline',
  checkin: 'checkbox-outline',
  progress: 'trending-up-outline',
  profile: 'person-outline',
};

export function TabIcon({ name, color, size }: { name: TabName; color: string; size: number }) {
  return <Ionicons name={ICONS[name]} size={size} color={color} />;
}
