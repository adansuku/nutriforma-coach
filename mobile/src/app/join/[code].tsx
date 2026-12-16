import { useLocalSearchParams } from 'expo-router';
import { JoinScreen } from '@/features/coach/join-screen';
import { normalizeInvitationCode } from '@/features/coach/invitation';

// Client invitation link: nutriforma://join/<code> (web: /join/<code>).
// Lives outside the (app) group so the auth gate never bounces it.
export default function Join() {
  const { code } = useLocalSearchParams<{ code: string }>();

  return <JoinScreen code={normalizeInvitationCode(String(code ?? ''))} />;
}
