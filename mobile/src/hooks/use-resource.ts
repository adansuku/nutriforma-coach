import { useFocusEffect } from 'expo-router';
import { useCallback, useEffect, useMemo, useRef, useState, type DependencyList, type SetStateAction } from 'react';
import { errorKind, isNotFound, type ErrorKind } from '@/api/client';

export type ResourceStatus = 'loading' | 'ready' | 'error';

export type ResourceOptions = {
  /**
   * Reload every time the screen gains focus (back from a detail, tab switch).
   * Must stay the same for the life of the component. Needs a navigator.
   */
  onFocus?: boolean;
  /** A 404 is "nothing here": `status` becomes `ready` with `data = null`. */
  notFoundAsEmpty?: boolean;
};

export type Resource<T> = {
  /**
   * `loading` until the first answer for the current `deps`; later reloads
   * (focus, Reintentar) keep `ready` and set `refreshing`. A change of `deps`
   * starts over from `loading` so data of another id is never shown.
   */
  status: ResourceStatus;
  /** Last loaded value; null before the first load and for a 404 with `notFoundAsEmpty`. */
  data: T | null;
  /** The thrown value of the last failed load, or null. */
  error: unknown;
  /** Kind of `error` for `ErrorState`; null while there is no error. */
  kind: ErrorKind | null;
  /** A reload is in flight while data is already on screen. */
  refreshing: boolean;
  /** Loads again (the Reintentar button). An error with no data goes back to `loading`. */
  reload: () => Promise<void>;
  /** Local update after a mutation (optimistic marks); the next load replaces it. */
  setData: (next: SetStateAction<T | null>) => void;
};

type State<T> = Omit<Resource<T>, 'reload' | 'setData'>;

const INITIAL: State<never> = { status: 'loading', data: null, error: null, kind: null, refreshing: false };

// Runs `effect` whenever it changes; the non-focus twin of useFocusEffect.
function useChangeEffect(effect: () => void) {
  useEffect(effect, [effect]);
}

/**
 * Loading / ready / error for one API read (NUTRI-112). Late answers of an
 * older load (deps changed, a quicker reload) are ignored, and nothing is set
 * after unmount. A failed background refresh keeps the data on screen with
 * `status: 'ready'` and exposes `error`; only a failure without data turns the
 * screen into `error`.
 *
 * ```ts
 * const plan = useResource(() => plansApi.getTraining(id), [id], { onFocus: true, notFoundAsEmpty: true });
 * if (plan.status === 'loading') return <SkeletonCard />;
 * if (plan.status === 'error') return <ErrorState kind={plan.kind} onRetry={plan.reload} />;
 * if (!plan.data) return <EmptyState … />;
 * ```
 */
export function useResource<T>(loader: () => Promise<T>, deps: DependencyList, options: ResourceOptions = {}): Resource<T> {
  const { onFocus = false, notFoundAsEmpty = false } = options;
  const [state, setState] = useState<State<T>>(INITIAL);
  const latest = useRef(0);
  const mounted = useRef(true);
  const loaderRef = useRef(loader);
  // A new object whenever `deps` (the caller's list, like useEffect's)
  // change; tells a reload apart from a load for a new key.
  // eslint-disable-next-line react-hooks/exhaustive-deps
  const depsKey = useMemo(() => ({}), deps);
  const loadedKey = useRef<object | null>(null);

  useEffect(() => {
    loaderRef.current = loader;
  });

  useEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
    };
  }, []);

  const run = useCallback(async () => {
    const id = ++latest.current;
    const current = () => mounted.current && id === latest.current;
    // Another id/day/range: the data on screen belongs to the old key, so it
    // must not stay as `ready` (a stays-mounted route would show the previous
    // plan, or keep it silently if the new load fails).
    const keyChanged = loadedKey.current !== depsKey;
    loadedKey.current = depsKey;
    setState((s) =>
      s.status === 'ready' && !keyChanged
        ? { ...s, refreshing: true }
        : { status: 'loading', data: null, error: null, kind: null, refreshing: false },
    );
    try {
      const data = await loaderRef.current();
      if (current()) setState({ status: 'ready', data, error: null, kind: null, refreshing: false });
    } catch (error) {
      if (!current()) return;
      if (notFoundAsEmpty && isNotFound(error)) {
        setState({ status: 'ready', data: null, error: null, kind: null, refreshing: false });
        return;
      }
      setState((s) =>
        s.status === 'ready'
          ? { ...s, error, kind: errorKind(error), refreshing: false }
          : { status: 'error', data: null, error, kind: errorKind(error), refreshing: false },
      );
    }
  }, [notFoundAsEmpty, depsKey]);

  const trigger = useCallback(() => {
    run();
  }, [run]);
  // The option picks the hook once per component, so hook order is stable.
  const useTrigger = onFocus ? useFocusEffect : useChangeEffect;
  useTrigger(trigger);

  const setData = useCallback((next: SetStateAction<T | null>) => {
    setState((s) => ({
      ...s,
      data: typeof next === 'function' ? (next as (prev: T | null) => T | null)(s.data) : next,
    }));
  }, []);

  return { ...state, reload: run, setData };
}
