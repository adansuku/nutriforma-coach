import { Redirect, Tabs } from 'expo-router';
import { Easing } from 'react-native';
import { useAuth } from '@/auth/context';
import { TabBar } from '@/components/ui/tab-bar';
import { useMotion } from '@/hooks/use-motion';
import { t } from '@/i18n';

// Protected athlete tabs. Redirects to login if there is no session.
export default function AppLayout() {
  const { user, hasProfile, loading } = useAuth();
  const motion = useMotion();

  if (loading) return null;
  if (!user) return <Redirect href="/login" />;
  // Coach accounts work in the web /admin, not in the athlete tabs (NUTRI-074).
  if (user.role === 'coach') return <Redirect href="/coach-web" />;
  // No profile yet → must complete onboarding first.
  if (hasProfile === false) return <Redirect href="/onboarding" />;

  // The custom tab bar draws the icon + label pair, the active pill and the
  // "Hoy" label; these titles are what navigation/analytics see.
  // `history`: back (header arrow, Android button and gesture) returns to the
  // previous screen instead of the first tab (NUTRI-105).
  // Screens cross-fade (`Motion.fast`, ease-out) when the tab changes, also
  // for the hidden detail routes; nothing moves under Reduce Motion (T3).
  return (
    <Tabs
      backBehavior="history"
      tabBar={(props) => <TabBar {...props} />}
      screenOptions={{
        headerShown: false,
        animation: motion.reduceMotion ? 'none' : 'fade',
        transitionSpec: {
          animation: 'timing',
          config: { duration: motion.duration('fast'), easing: Easing.out(Easing.cubic) },
        },
      }}
    >
      <Tabs.Screen name="plan" options={{ title: t('tab.today') }} />
      <Tabs.Screen name="checkin" options={{ title: t('tab.checkin') }} />
      <Tabs.Screen name="progress" options={{ title: t('tab.progress') }} />
      <Tabs.Screen name="profile" options={{ title: t('tab.profile') }} />
      {/* Not tabs: secondary screens kept as hidden tab routes (no stack, see
          context/decisions/app-back-via-tab-history.md). The tab bar marks the
          parent tab of each one (PARENT_TAB in components/ui/tab-bar.tsx):
          Perfil for the settings, Hoy for messages, notices and the details. */}
      <Tabs.Screen name="edit-profile" options={{ href: null }} />
      <Tabs.Screen name="injuries" options={{ href: null }} />
      <Tabs.Screen name="goal" options={{ href: null }} />
      <Tabs.Screen name="coach" options={{ href: null }} />
      <Tabs.Screen name="meal-times" options={{ href: null }} />
      <Tabs.Screen name="notification-preferences" options={{ href: null }} />
      <Tabs.Screen name="legal" options={{ href: null }} />
      <Tabs.Screen name="privacy" options={{ href: null }} />
      <Tabs.Screen name="messages" options={{ href: null }} />
      <Tabs.Screen name="notices" options={{ href: null }} />
      <Tabs.Screen name="training/[id]" options={{ href: null }} />
      <Tabs.Screen name="nutrition/[id]" options={{ href: null }} />
      <Tabs.Screen name="exercise/[id]" options={{ href: null }} />
      <Tabs.Screen name="recipe/[id]" options={{ href: null }} />
    </Tabs>
  );
}
