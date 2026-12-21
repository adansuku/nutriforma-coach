import { useEffect, useState } from 'react';
import { errorKind, type ErrorKind } from '@/api/client';
import { listSports, type Sport } from '@/api/sports';

type State = { status: 'loading' | 'error' | 'ready'; sports: Sport[]; kind: ErrorKind | null };

const LOADING: State = { status: 'loading', sports: [], kind: null };

// Loads the sports catalogue once per wizard, so it is usually ready by the
// time the athlete reaches the sport question.
export function useSports() {
  const [state, setState] = useState<State>(LOADING);
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    let active = true;
    listSports()
      .then((sports) => active && setState({ status: 'ready', sports, kind: null }))
      // The kind lets the picker tell «no connection» from a server failure.
      .catch((error) => active && setState({ status: 'error', sports: [], kind: errorKind(error) }));

    return () => {
      active = false;
    };
  }, [attempt]);

  const retry = () => {
    setState(LOADING);
    setAttempt((n) => n + 1);
  };

  return { ...state, retry };
}
