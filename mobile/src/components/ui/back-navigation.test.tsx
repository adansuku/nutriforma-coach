import { Stack } from 'expo-router';
import { renderRouter, screen, testRouter, fireEvent } from 'expo-router/testing-library';
import { Text } from 'react-native';
import AppLayout from '@/app/(app)/_layout';
import { ScreenHeader } from '@/components/ui/screen-header';

// Real navigator: the actual (app) tabs layout with stub screens (NUTRI-105).
jest.mock('@/auth/context', () => ({
  useAuth: () => ({ user: { role: 'client' }, hasProfile: true, loading: false }),
}));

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
};

const pressBack = () => fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));

describe('back from the hidden tab screens', () => {
  it.each(['edit-profile', 'injuries', 'coach', 'meal-times'])('%s goes back to Perfil', (name) => {
    const app = renderRouter(routes, { initialUrl: '/plan' });
    testRouter.navigate('/profile');
    testRouter.push(`/${name}`);

    pressBack();

    expect(app.getPathname()).toBe('/profile');
  });

  it('keeps the whole trail: coach → Perfil → Hoy (header and system back)', () => {
    renderRouter(routes, { initialUrl: '/plan' });
    testRouter.navigate('/profile');
    testRouter.push('/coach');

    testRouter.back('/profile');
    testRouter.back('/plan');
  });

  it('falls back to Perfil when the screen was opened directly', () => {
    const app = renderRouter(routes, { initialUrl: '/coach' });
    expect(testRouter.canGoBack()).toBe(false);

    pressBack();

    expect(app.getPathname()).toBe('/profile');
  });
});
