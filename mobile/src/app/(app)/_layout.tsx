import { Redirect, Tabs } from 'expo-router';
import { useAuth } from '@/auth/context';
import { Brand } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { TabIcon } from '@/components/ui/tab-icon';

// Protected app tabs. Redirects to login if there is no session.
export default function AppLayout() {
  const { user, hasProfile, loading } = useAuth();
  const c = useColors();

  if (loading) return null;
  if (!user) return <Redirect href="/login" />;
  // No profile yet → must complete onboarding first.
  if (hasProfile === false) return <Redirect href="/onboarding" />;

  return (
    <Tabs
      screenOptions={{
        headerShown: false,
        tabBarActiveTintColor: Brand.greenDeep,
        tabBarInactiveTintColor: c.textSecondary,
        tabBarStyle: { backgroundColor: c.background, borderTopColor: c.border },
      }}
    >
      <Tabs.Screen name="plan" options={{ title: 'Plan', tabBarIcon: ({ color, size }) => <TabIcon name="plan" color={String(color)} size={size} /> }} />
      <Tabs.Screen name="checkin" options={{ title: 'Check-in', tabBarIcon: ({ color, size }) => <TabIcon name="checkin" color={String(color)} size={size} /> }} />
      <Tabs.Screen name="progress" options={{ title: 'Progreso', tabBarIcon: ({ color, size }) => <TabIcon name="progress" color={String(color)} size={size} /> }} />
      <Tabs.Screen name="profile" options={{ title: 'Perfil', tabBarIcon: ({ color, size }) => <TabIcon name="profile" color={String(color)} size={size} /> }} />
      {/* Not a tab — reachable from the Profile screen. */}
      <Tabs.Screen name="edit-profile" options={{ href: null }} />
      <Tabs.Screen name="injuries" options={{ href: null }} />
    </Tabs>
  );
}
