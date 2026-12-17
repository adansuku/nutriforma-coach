import React from 'react';
import { render, screen } from '@testing-library/react-native';
import Index from '@/app/index';
import AppLayout from '@/app/(app)/_layout';
import CoachLayout from '@/app/(coach)/_layout';

// Role routing (NUTRI-050): coaches go to the panel, athletes keep their app.

const mockAuth: { user: unknown; hasProfile: boolean | null; loading: boolean } = {
  user: null,
  hasProfile: null,
  loading: false,
};

jest.mock('@/auth/context', () => ({
  useAuth: () => ({ ...mockAuth, signOut: jest.fn(), refreshUser: jest.fn() }),
}));

jest.mock('expo-router', () => {
  const { Text } = jest.requireActual('react-native');
  const Tabs = () => <Text>athlete-tabs</Text>;
  Tabs.Screen = function TabsScreen() {
    return null;
  };
  return {
    Redirect: ({ href }: { href: string }) => <Text>{`redirect:${href}`}</Text>,
    Slot: () => <Text>panel-content</Text>,
    Tabs,
    usePathname: () => '/panel',
    useRouter: () => ({ navigate: jest.fn(), replace: jest.fn(), push: jest.fn() }),
  };
});

// Icons load their font asynchronously; they are decoration here.
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));

jest.mock('react-native-safe-area-context', () => ({
  useSafeAreaInsets: () => ({ top: 0, bottom: 0, left: 0, right: 0 }),
}));

const athlete = { id: 'u1', email: 'luis@x.com', name: 'Luis', role: 'athlete', subscription: 'free', memberships: [] };
const coach = {
  id: 'u2',
  email: 'ana@x.com',
  name: 'Ana',
  role: 'coach',
  subscription: 'free',
  memberships: [{ id: 'm1', organization_id: 'o1', organization_name: 'Ana Training', role: 'owner' }],
};

function signedAs(user: unknown, hasProfile: boolean | null = true) {
  mockAuth.user = user;
  mockAuth.hasProfile = hasProfile;
  mockAuth.loading = false;
}

describe('entry gate', () => {
  it('sends guests to welcome', () => {
    signedAs(null, null);
    render(<Index />);
    expect(screen.getByText('redirect:/welcome')).toBeOnTheScreen();
  });

  it('sends a coach to the panel even without a profile', () => {
    signedAs(coach, false);
    render(<Index />);
    expect(screen.getByText('redirect:/panel')).toBeOnTheScreen();
  });

  it('keeps athletes without a profile in onboarding', () => {
    signedAs(athlete, false);
    render(<Index />);
    expect(screen.getByText('redirect:/onboarding')).toBeOnTheScreen();
  });

  it('keeps athletes with a profile in the app', () => {
    signedAs(athlete, true);
    render(<Index />);
    expect(screen.getByText('redirect:/(app)/plan')).toBeOnTheScreen();
  });

  it('fails open to the app when the profile state is unknown', () => {
    signedAs(athlete, null);
    render(<Index />);
    expect(screen.getByText('redirect:/(app)/plan')).toBeOnTheScreen();
  });

  it('treats a user without role (older payloads) as an athlete', () => {
    signedAs({ ...athlete, role: undefined }, true);
    render(<Index />);
    expect(screen.getByText('redirect:/(app)/plan')).toBeOnTheScreen();
  });
});

describe('(app) layout', () => {
  it('redirects coaches to the panel', () => {
    signedAs(coach, false);
    render(<AppLayout />);
    expect(screen.getByText('redirect:/panel')).toBeOnTheScreen();
  });

  it('renders the athlete tabs for an athlete with a profile', () => {
    signedAs(athlete, true);
    render(<AppLayout />);
    expect(screen.getByText('athlete-tabs')).toBeOnTheScreen();
  });

  it('still sends athletes without a profile to onboarding', () => {
    signedAs(athlete, false);
    render(<AppLayout />);
    expect(screen.getByText('redirect:/onboarding')).toBeOnTheScreen();
  });

  it('sends guests to login', () => {
    signedAs(null, null);
    render(<AppLayout />);
    expect(screen.getByText('redirect:/login')).toBeOnTheScreen();
  });
});

describe('(coach) layout', () => {
  it('sends guests to login', () => {
    signedAs(null, null);
    render(<CoachLayout />);
    expect(screen.getByText('redirect:/login')).toBeOnTheScreen();
  });

  it('sends athletes back to their app', () => {
    signedAs(athlete, true);
    render(<CoachLayout />);
    expect(screen.getByText('redirect:/plan')).toBeOnTheScreen();
  });

  it('renders the panel for a coach', () => {
    signedAs(coach, false);
    render(<CoachLayout />);
    expect(screen.getByText('panel-content')).toBeOnTheScreen();
    expect(screen.queryByText(/redirect:/)).toBeNull();
  });

  it('waits while the session is loading', () => {
    mockAuth.user = null;
    mockAuth.loading = true;
    render(<CoachLayout />);
    expect(screen.queryByText(/redirect:/)).toBeNull();
  });
});
