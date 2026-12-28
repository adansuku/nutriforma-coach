import { useCallback, useRef, useState } from 'react';

/**
 * Tracks which items have a request in flight so a second tap on the same
 * check is ignored until the first one settles. The ref answers
 * synchronously (two taps in the same frame); the state drives the UI.
 */
export function useInFlight() {
  const pending = useRef(new Set<string>());
  const [busy, setBusy] = useState<ReadonlySet<string>>(() => new Set());

  const start = useCallback((key: string) => {
    if (pending.current.has(key)) return false;
    pending.current.add(key);
    setBusy(new Set(pending.current));

    return true;
  }, []);

  const finish = useCallback((key: string) => {
    pending.current.delete(key);
    setBusy(new Set(pending.current));
  }, []);

  return { busy, start, finish };
}
