import { useState } from 'react';
import { acceptClientInvitation, type CoachLink } from '@/api/coach';
import { coachErrorMessage } from './invitation';

/**
 * Accept a client invitation by code, tracking which one is in flight and
 * the inline error of each. `onAccepted` runs after the link exists (refresh
 * the user, navigate…); its own failures do not undo or mask the accept.
 */
export function useAcceptInvitation(onAccepted: (coach: CoachLink) => void | Promise<void>) {
  const [acceptingCode, setAcceptingCode] = useState<string | null>(null);
  const [errors, setErrors] = useState<Record<string, string>>({});

  const accept = async (code: string) => {
    if (acceptingCode) return;
    setAcceptingCode(code);
    setErrors((prev) => {
      const next = { ...prev };
      delete next[code];
      return next;
    });
    let coach: CoachLink;
    try {
      coach = await acceptClientInvitation(code);
    } catch (error) {
      setErrors((prev) => ({ ...prev, [code]: coachErrorMessage(error, 'coach.acceptError') }));
      setAcceptingCode(null);
      return;
    }
    try {
      await onAccepted(coach);
    } catch {
      // The link was created; a failed follow-up refresh is not an accept error.
    } finally {
      setAcceptingCode(null);
    }
  };

  return {
    accept,
    acceptingCode,
    errorFor: (code: string): string | null => errors[code] ?? null,
  };
}
