import React from 'react';
import { render, screen } from '@testing-library/react-native';
import Index from '@/app/index';
import AppLayout from '@/app/(app)/_layout';

// Role routing (NUTRI-074): the app is athlete-only. Coaches go to the
// web-panel notice; athletes keep their flow exactly as before.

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
    Tabs,
  };
});

const athlete = { id: 'u1', email: 'luis@x.com', name: 'Luis', role: 'athlete', subscription: 'free' };
const coachAccount = { id: 'u2', email: 'ana@x.com', name: 'Ana', role: 'coach', subscription: 'free' };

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

  it('sends a coach to the web-panel notice even without a profile', () => {
    signedAs(coachAccount, false);
    render(<Index />);
    expect(screen.getByText('redirect:/coach-web')).toBeOnTheScreen();
  });

  it('sends a coach with a profile to the notice too, never to the plan', () => {
    signedAs(coachAccount, true);
    render(<Index />);
    expect(screen.getByText('redirect:/coach-web')).toBeOnTheScreen();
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

  it('waits while the session is loading', () => {
    mockAuth.user = null;
    mockAuth.loading = true;
    render(<Index />);
    expect(screen.queryByText(/redirect:/)).toBeNull();
  });
});

describe('(app) layout', () => {
  it('redirects a coach deep-linking into the athlete app to the notice', () => {
    signedAs(coachAccount, true);
    render(<AppLayout />);
    expect(screen.getByText('redirect:/coach-web')).toBeOnTheScreen();
    expect(screen.queryByText('athlete-tabs')).toBeNull();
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
