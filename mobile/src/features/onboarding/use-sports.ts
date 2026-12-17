import { useEffect, useState } from 'react';
import { listSports, type Sport } from '@/api/sports';

type State = { status: 'loading' | 'error' | 'ready'; sports: Sport[] };

const LOADING: State = { status: 'loading', sports: [] };

// Loads the sports catalogue once per wizard, so it is usually ready by the
// time the athlete reaches the sport question.
export function useSports() {
  const [state, setState] = useState<State>(LOADING);
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    let active = true;
    listSports()
      .then((sports) => active && setState({ status: 'ready', sports }))
      .catch(() => active && setState({ status: 'error', sports: [] }));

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
