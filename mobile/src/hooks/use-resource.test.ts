import { act, renderHook, waitFor } from '@testing-library/react-native';
import { ApiError } from '@/api/client';
import { useResource } from './use-resource';

let mockRefocus: () => void = () => {};
jest.mock('expo-router', () => ({
  useFocusEffect: (callback: () => void) => {
    mockRefocus = callback;
    jest.requireActual('react').useEffect(callback, [callback]);
  },
}));

// A promise the test settles by hand, to control the order of answers.
function deferred<T>() {
  let resolve!: (value: T) => void;
  let reject!: (error: unknown) => void;
  const promise = new Promise<T>((res, rej) => {
    resolve = res;
    reject = rej;
  });
  return { promise, resolve, reject };
}

describe('useResource', () => {
  it('goes from loading to ready with the data', async () => {
    const { result } = renderHook(() => useResource(() => Promise.resolve({ id: 1 }), []));

    expect(result.current.status).toBe('loading');
    await waitFor(() => expect(result.current.status).toBe('ready'));
    expect(result.current.data).toEqual({ id: 1 });
    expect(result.current.kind).toBeNull();
  });

  it('reports the error kind and recovers on reload', async () => {
    const loader = jest
      .fn()
      .mockRejectedValueOnce(new ApiError(0, 'sin red', 'offline'))
      .mockResolvedValueOnce('ok');
    const { result } = renderHook(() => useResource(loader, []));

    await waitFor(() => expect(result.current.status).toBe('error'));
    expect(result.current.kind).toBe('offline');
    expect(result.current.data).toBeNull();

    await act(() => result.current.reload());
    expect(result.current).toMatchObject({ status: 'ready', data: 'ok', error: null, kind: null });
  });

  it('counts an unknown failure as a server error', async () => {
    const { result } = renderHook(() => useResource(() => Promise.reject(new Error('boom')), []));

    await waitFor(() => expect(result.current.status).toBe('error'));
    expect(result.current.kind).toBe('server');
  });

  it('maps a 404 to empty data when asked', async () => {
    const notFound = () => Promise.reject(new ApiError(404, 'No existe'));
    const empty = renderHook(() => useResource(notFound, [], { notFoundAsEmpty: true }));
    const strict = renderHook(() => useResource(notFound, []));

    await waitFor(() => expect(empty.result.current.status).toBe('ready'));
    expect(empty.result.current.data).toBeNull();
    await waitFor(() => expect(strict.result.current.status).toBe('error'));
    expect(strict.result.current.kind).toBe('http');
  });

  it('ignores a stale answer when the deps change', async () => {
    const first = deferred<string>();
    const second = deferred<string>();
    const answers: Record<string, Promise<string>> = { a: first.promise, b: second.promise };
    const { result, rerender } = renderHook(({ id }: { id: string }) => useResource(() => answers[id], [id]), {
      initialProps: { id: 'a' },
    });

    rerender({ id: 'b' });
    await act(async () => second.resolve('B'));
    await act(async () => first.resolve('A'));

    expect(result.current.data).toBe('B');
  });

  it('keeps the data on screen when a background refresh fails', async () => {
    const loader = jest.fn().mockResolvedValueOnce('first').mockRejectedValueOnce(new ApiError(503, 'caído'));
    const { result } = renderHook(() => useResource(loader, []));
    await waitFor(() => expect(result.current.status).toBe('ready'));

    await act(() => result.current.reload());
    expect(result.current).toMatchObject({ status: 'ready', data: 'first', kind: 'server', refreshing: false });
  });

  it('reloads on focus when asked', async () => {
    const loader = jest.fn().mockResolvedValueOnce(1).mockResolvedValueOnce(2);
    const { result } = renderHook(() => useResource(loader, [], { onFocus: true }));
    await waitFor(() => expect(result.current.data).toBe(1));

    await act(async () => mockRefocus());
    expect(result.current.data).toBe(2);
    expect(loader).toHaveBeenCalledTimes(2);
  });

  it('lets the screen update the data locally', async () => {
    const { result } = renderHook(() => useResource(() => Promise.resolve([1]), []));
    await waitFor(() => expect(result.current.status).toBe('ready'));

    act(() => result.current.setData((list) => [...(list ?? []), 2]));
    expect(result.current.data).toEqual([1, 2]);
  });
});
