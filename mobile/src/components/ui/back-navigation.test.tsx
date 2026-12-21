import { Stack } from 'expo-router';
import { renderRouter, screen, testRouter, fireEvent } from 'expo-router/testing-library';
import { Text } from 'react-native';
import AppLayout from '@/app/(app)/_layout';
import Goal from '@/app/(app)/goal';
import Legal from '@/app/(app)/legal';
import Messages from '@/app/(app)/messages';
import Notices from '@/app/(app)/notices';
import NotificationPreferences from '@/app/(app)/notification-preferences';
import Privacy from '@/app/(app)/privacy';
import { ScreenHeader } from '@/components/ui/screen-header';

// Real navigator: the actual (app) tabs layout (NUTRI-105, NUTRI-111). The
// screens whose back fallback matters render for real, with their API calls
// held in loading (their header is there while loading); the rest are stubs.
jest.mock('@/auth/context', () => ({
  useAuth: () => ({ user: { role: 'client' }, hasProfile: true, loading: false, signOut: jest.fn() }),
}));

const pending = () => new Promise<never>(() => {});
jest.mock('@/api/notices', () => ({ listNotices: jest.fn(() => pending()), markRead: jest.fn(), markAllRead: jest.fn() }));
jest.mock('@/api/notification-preferences', () => ({
  getNotificationPreferences: jest.fn(() => pending()),
  updateNotificationPreferences: jest.fn(),
}));
jest.mock('@/api/messages', () => ({
  ...jest.requireActual('@/api/messages'),
  listMessages: jest.fn(() => pending()),
  markConversationRead: jest.fn(() => pending()),
}));
jest.mock('@/api/goals', () => ({ listGoals: jest.fn(() => pending()) }));
jest.mock('@/api/profile', () => ({ getProfile: jest.fn(() => pending()) }));

// expo-router's testing library re-mocks reanimated with its bundled mock,
// which cannot load here and leaves an empty module. Hand it a minimal one:
// the screens rendered here read useReducedMotion and Animated.View, and the
// loading Skeleton (NUTRI-112) a static shared value.
jest.mock('react-native-reanimated/mock', () => {
  const { View, Text, ScrollView, Image } = jest.requireActual('react-native');
  return {
    __esModule: true,
    default: { View, Text, ScrollView, Image, createAnimatedComponent: (C: unknown) => C, call: () => {} },
    useReducedMotion: () => false,
    useSharedValue: (value: unknown) => ({ get: () => value, set: () => {} }),
    useAnimatedStyle: (style: () => object) => style(),
    withRepeat: (animation: unknown) => animation,
    withTiming: (value: unknown) => value,
    cancelAnimation: () => {},
  };
});

// Icons load their font asynchronously; irrelevant here and noisy under act().
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));

const Root = () => <Stack screenOptions={{ headerShown: false }} />;

function stub(title: string) {
  return function Screen() {
    return (
      <>
        <ScreenHeader title={title} />
        <Text>{`screen:${title}`}</Text>
      </>
    );
  };
}

const routes = {
  _layout: Root,
  '(app)/_layout': AppLayout,
  '(app)/plan': stub('plan'),
  '(app)/checkin': stub('checkin'),
  '(app)/progress': stub('progress'),
  '(app)/profile': stub('profile'),
  '(app)/edit-profile': stub('edit-profile'),
  '(app)/injuries': stub('injuries'),
  '(app)/coach': stub('coach'),
  '(app)/meal-times': stub('meal-times'),
  '(app)/goal': Goal,
  '(app)/legal': Legal,
  '(app)/privacy': Privacy,
  '(app)/messages': Messages,
  '(app)/notices': Notices,
  '(app)/notification-preferences': NotificationPreferences,
  '(app)/training/[id]': stub('training'),
  '(app)/nutrition/[id]': stub('nutrition'),
  '(app)/exercise/[id]': stub('exercise'),
  '(app)/recipe/[id]': stub('recipe'),
};

const pressBack = () => fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));
const tab = (name: string) => screen.getByRole('tab', { name });

describe('back from the hidden tab screens', () => {
  it.each(['edit-profile', 'injuries', 'coach', 'meal-times', 'goal', 'legal', 'privacy', 'notification-preferences'])(
    '%s goes back to Perfil',
    (name) => {
      const app = renderRouter(routes, { initialUrl: '/plan' });
      testRouter.navigate('/profile');
      testRouter.push(`/${name}`);

      pressBack();

      expect(app.getPathname()).toBe('/profile');
    },
  );

  it.each(['messages', 'notices'])('%s goes back to Hoy', (name) => {
    const app = renderRouter(routes, { initialUrl: '/plan' });
    testRouter.push(`/${name}`);

    pressBack();

    expect(app.getPathname()).toBe('/plan');
  });

  it.each([
    ['messages', '/profile'],
    ['notices', '/profile'],
    ['notification-preferences', '/notices'],
    ['privacy', '/legal'],
    ['goal', '/progress'],
  ])('%s goes back to where it was opened from (%s)', (name, from) => {
    const app = renderRouter(routes, { initialUrl: '/plan' });
    testRouter.navigate(from);
    testRouter.push(`/${name}`);

    pressBack();

    expect(app.getPathname()).toBe(from);
  });

  it('keeps the whole trail: coach → Perfil → Hoy (header and system back)', () => {
    renderRouter(routes, { initialUrl: '/plan' });
    testRouter.navigate('/profile');
    testRouter.push('/coach');

    testRouter.back('/profile');
    testRouter.back('/plan');
  });

  it.each(['messages', 'notices', 'training/1', 'nutrition/1'])(
    'system back (Android button, gesture) from %s returns to Hoy',
    (path) => {
      renderRouter(routes, { initialUrl: '/plan' });
      testRouter.navigate('/progress');
      testRouter.navigate('/plan');
      testRouter.push(`/${path}`);

      // History, not the first tab: Hoy, then the tab before it.
      testRouter.back('/plan');
      testRouter.back('/progress');
    },
  );

  it.each([
    ['coach', '/profile'],
    ['goal', '/profile'],
    ['legal', '/profile'],
    ['privacy', '/profile'],
    ['notification-preferences', '/profile'],
    ['messages', '/plan'],
    ['notices', '/plan'],
  ])('%s opened directly falls back to %s', (name, fallback) => {
    const app = renderRouter(routes, { initialUrl: `/${name}` });
    expect(testRouter.canGoBack()).toBe(false);

    pressBack();

    expect(app.getPathname()).toBe(fallback);
  });
});

describe('the tab bar on hidden screens (A1, B17)', () => {
  it.each(['injuries', 'privacy', 'notification-preferences', 'goal'])('%s marks Perfil', (name) => {
    renderRouter(routes, { initialUrl: '/plan' });
    testRouter.navigate('/profile');
    testRouter.push(`/${name}`);

    expect(tab('Perfil')).toBeSelected();
    expect(tab('Hoy')).not.toBeSelected();
  });

  it.each(['messages', 'notices', 'training/1'])('%s marks Hoy', (path) => {
    renderRouter(routes, { initialUrl: '/plan' });
    testRouter.push(`/${path}`);

    expect(tab('Hoy')).toBeSelected();
    expect(tab('Perfil')).not.toBeSelected();
  });

  it.each([
    ['edit-profile', 'Perfil'],
    ['injuries', 'Perfil'],
    ['goal', 'Perfil'],
    ['meal-times', 'Perfil'],
    ['coach', 'Perfil'],
    ['notification-preferences', 'Perfil'],
    ['legal', 'Perfil'],
    ['privacy', 'Perfil'],
    ['messages', 'Hoy'],
    ['notices', 'Hoy'],
    ['training/1', 'Hoy'],
    ['nutrition/1', 'Hoy'],
    ['exercise/1', 'Hoy'],
    ['recipe/1', 'Hoy'],
  ])('%s opened from Check-in marks exactly one tab: %s', (path, parent) => {
    renderRouter(routes, { initialUrl: '/checkin' });
    testRouter.push(`/${path}`);

    expect(tab(parent)).toBeSelected();
    expect(screen.getAllByRole('tab').filter((node) => node.props.accessibilityState?.selected)).toHaveLength(1);
  });

  it('marks Hoy for messages opened from Perfil: the parent is fixed, not the origin', () => {
    renderRouter(routes, { initialUrl: '/profile' });
    testRouter.push('/messages');

    expect(tab('Hoy')).toBeSelected();
  });

  it('pressing the marked parent tab from a hidden child goes to it', () => {
    const app = renderRouter(routes, { initialUrl: '/plan' });
    testRouter.navigate('/profile');
    testRouter.push('/privacy');

    fireEvent.press(tab('Perfil'));

    expect(app.getPathname()).toBe('/profile');
  });
});
