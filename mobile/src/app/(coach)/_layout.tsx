import { Redirect, Slot } from 'expo-router';
import { useAuth } from '@/auth/context';
import { PanelShell } from '@/features/coach-panel/panel-shell';
import { CenteredSpinner } from '@/features/coach-panel/ui';

// Coach panel (NUTRI-050): desktop-first on web, usable on tablet and phone.
// Only coach accounts get in; athletes go back to their app, guests to login.
export default function CoachLayout() {
  const { user, loading } = useAuth();

  if (loading) return <CenteredSpinner />;
  if (!user) return <Redirect href="/login" />;
  if (user.role !== 'coach') return <Redirect href="/plan" />;

  return (
    <PanelShell>
      <Slot />
    </PanelShell>
  );
}
