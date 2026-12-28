import { Stack } from 'expo-router';
import { renderRouter, screen } from 'expo-router/testing-library';
import AppLayout from '@/app/(app)/_layout';
import Join from '@/app/join/[code]';
import * as coachApi from '@/api/coach';

// The invitation deep link `/join/<code>` must keep resolving to the join
// screen next to the (app) tabs: NUTRI-111 moved no routes (decision
// app-back-via-tab-history), and this pins it through the real router.
jest.mock('@/auth/context', () => ({
  useAuth: () => ({ user: null, hasProfile: null, loading: false, refreshUser: jest.fn() }),
}));
jest.mock('@/api/coach');
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));
// expo-router's testing library re-mocks reanimated with a bundled mock that
// cannot load here (same workaround as components/ui/back-navigation.test.tsx).
// Reduced motion on, so the join screen's Reveal skips its entering animation.
jest.mock('react-native-reanimated/mock', () => {
  const { View, Text, ScrollView, Image } = jest.requireActual('react-native');
  return {
    __esModule: true,
    default: { View, Text, ScrollView, Image, createAnimatedComponent: (C: unknown) => C, call: () => {} },
    useReducedMotion: () => true,
    // The loading skeleton (NUTRI-112) builds its pulse even when static.
    useSharedValue: (value: number) => ({ get: () => value, set: () => {} }),
    useAnimatedStyle: () => ({}),
    withRepeat: (animation: unknown) => animation,
    withTiming: (value: unknown) => value,
    cancelAnimation: () => {},
  };
});

const mockPreview = coachApi.previewClientInvitation as jest.Mock;

const Root = () => <Stack screenOptions={{ headerShown: false }} />;
const Stub = () => null;

describe('/join/<code> deep link', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockPreview.mockResolvedValue({
      coach_name: 'Ana',
      organization_name: 'Ana Training',
      email: null,
      status: 'invited',
      expires_at: null,
    });
  });

  it('opens the join screen with the normalized code', async () => {
    const app = renderRouter(
      {
        _layout: Root,
        'join/[code]': Join,
        login: Stub,
        '(app)/_layout': AppLayout,
        '(app)/plan': Stub,
      },
      { initialUrl: '/join/k7px9qam' },
    );

    expect(await screen.findByText('Invitación de Ana')).toBeOnTheScreen();
    expect(app.getPathname()).toBe('/join/k7px9qam');
    expect(mockPreview).toHaveBeenCalledWith('K7PX9QAM');
  });
});
