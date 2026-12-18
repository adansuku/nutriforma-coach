import { useSegments } from 'expo-router';
import Head from 'expo-router/head';
import { Platform } from 'react-native';
import { t, type Key } from '@/i18n';

// One entry per route of src/app, without the `(group)` segments.
export const PAGE_TITLE_KEYS: Record<string, Key> = {
  '': 'pagetitle.index',
  '+not-found': 'pagetitle.notFound',
  welcome: 'pagetitle.welcome',
  login: 'pagetitle.login',
  'forgot-password': 'pagetitle.forgotPassword',
  'reset-password': 'pagetitle.resetPassword',
  onboarding: 'pagetitle.onboarding',
  'join/[code]': 'pagetitle.join',
  'coach-web': 'pagetitle.coachWeb',
  plan: 'pagetitle.plan',
  checkin: 'pagetitle.checkin',
  progress: 'pagetitle.progress',
  profile: 'pagetitle.profile',
  'edit-profile': 'pagetitle.editProfile',
  injuries: 'pagetitle.injuries',
  goal: 'pagetitle.goal',
  coach: 'pagetitle.coach',
  'meal-times': 'pagetitle.mealTimes',
  legal: 'pagetitle.legal',
  privacy: 'pagetitle.privacy',
  notices: 'pagetitle.notices',
  messages: 'pagetitle.messages',
  'notification-preferences': 'pagetitle.notifprefs',
  'training/[id]': 'pagetitle.training',
  'nutrition/[id]': 'pagetitle.nutrition',
  'recipe/[id]': 'pagetitle.recipe',
  'exercise/[id]': 'pagetitle.exercise',
};

export function pageTitle(segments: readonly string[]): string {
  const route = segments.filter((segment) => !segment.startsWith('(')).join('/');
  const key = PAGE_TITLE_KEYS[route];
  return key ? t('pagetitle.format', { screen: t(key) }) : t('pagetitle.app');
}

// Browser tab title of the web build. It lives in the root layout and follows
// the route, so it is right in the static export (where the protected screens
// render nothing) and tabs that stay mounted cannot override each other.
export function PageTitle({ segments }: { segments?: readonly string[] }) {
  const current = useSegments();
  // On iOS `Head` drives Handoff, which the app does not use.
  if (Platform.OS !== 'web') return null;

  return (
    <Head>
      <title>{pageTitle(segments ?? current)}</title>
    </Head>
  );
}
