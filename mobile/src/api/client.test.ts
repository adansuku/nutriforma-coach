import { request, requestBinary, ApiError, deviceTimeZone, errorKind, errorMessage, isNotFound, REQUEST_TIMEOUT_MS } from './client';
import { getToken, saveToken } from './storage';

jest.mock('./storage', () => ({
  getToken: jest.fn(),
  saveToken: jest.fn(),
}));

const mockGetToken = getToken as jest.Mock;
const mockSaveToken = saveToken as jest.Mock;

// Build a Response-like object with just what request() reads.
function mockResponse({
  status = 200,
  ok = status >= 200 && status < 300,
  json = {},
  authHeader = null,
}: {
  status?: number;
  ok?: boolean;
  json?: unknown;
  authHeader?: string | null;
} = {}) {
  return {
    status,
    ok,
    headers: { get: (name: string) => (name === 'Authorization' ? authHeader : null) },
    json: jest.fn().mockResolvedValue(json),
  };
}

describe('request', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue(null);
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  // Only the Intl spy is restored: the global console spy of jest.setup stays.
  let intlSpy: jest.SpyInstance | undefined;
  afterEach(() => {
    intlSpy?.mockRestore();
    intlSpy = undefined;
  });

  it('sends JSON headers and prefixes the path with /v1', async () => {
    fetchMock.mockResolvedValue(mockResponse({ json: { ok: true } }));
    await request('/users/me');

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/users\/me$/);
    expect(init.headers['Content-Type']).toBe('application/json');
    expect(init.method).toBe('GET');
  });

  it('attaches the bearer token when present', async () => {
    mockGetToken.mockResolvedValue('abc123');
    fetchMock.mockResolvedValue(mockResponse());
    await request('/profiles/me');

    expect(fetchMock.mock.calls[0][1].headers.Authorization).toBe('Bearer abc123');
  });

  it('does not double-prefix a token that already starts with Bearer', async () => {
    mockGetToken.mockResolvedValue('Bearer xyz');
    fetchMock.mockResolvedValue(mockResponse());
    await request('/profiles/me');

    expect(fetchMock.mock.calls[0][1].headers.Authorization).toBe('Bearer xyz');
  });

  it('omits the Authorization header when auth is false', async () => {
    mockGetToken.mockResolvedValue('abc123');
    fetchMock.mockResolvedValue(mockResponse());
    await request('/auth/login', { method: 'POST', body: { email: 'a' }, auth: false });

    const init = fetchMock.mock.calls[0][1];
    expect(init.headers.Authorization).toBeUndefined();
    expect(init.body).toBe(JSON.stringify({ email: 'a' }));
    expect(mockGetToken).not.toHaveBeenCalled();
  });

  it('captures a refreshed token from the Authorization response header', async () => {
    fetchMock.mockResolvedValue(mockResponse({ authHeader: 'Bearer new-token' }));
    await request('/auth/login', { method: 'POST', auth: false });

    expect(mockSaveToken).toHaveBeenCalledWith('Bearer new-token');
  });

  it('returns undefined on 204 without parsing a body', async () => {
    const res = mockResponse({ status: 204 });
    fetchMock.mockResolvedValue(res);
    const result = await request('/auth/logout', { method: 'DELETE' });

    expect(result).toBeUndefined();
    expect(res.json).not.toHaveBeenCalled();
  });

  it('parses and returns the JSON body on success', async () => {
    fetchMock.mockResolvedValue(mockResponse({ json: { id: '1', email: 'a@b.c' } }));
    const result = await request<{ id: string }>('/users/me');

    expect(result).toEqual({ id: '1', email: 'a@b.c' });
  });

  it('throws ApiError carrying status and the error message on failure', async () => {
    fetchMock.mockResolvedValue(mockResponse({ status: 422, ok: false, json: { error: 'Invalid' } }));

    await expect(request('/profiles')).rejects.toMatchObject({ status: 422, message: 'Invalid' });
    await expect(request('/profiles')).rejects.toBeInstanceOf(ApiError);
  });

  it('types a 4xx as http and falls back to a plain message without an error field', async () => {
    fetchMock.mockResolvedValue(mockResponse({ status: 422, ok: false, json: {} }));

    await expect(request('/profiles')).rejects.toMatchObject({
      status: 422,
      kind: 'http',
      message: 'No pudimos completar la acción. Inténtalo de nuevo.',
    });
  });

  it('types a 5xx as server and says what to do, never "network" (NUTRI-112)', async () => {
    const res = { ...mockResponse({ status: 502, ok: false }), json: jest.fn().mockRejectedValue(new SyntaxError('<html>')) };
    fetchMock.mockResolvedValue(res);

    const failure = request('/profiles');
    await expect(failure).rejects.toBeInstanceOf(ApiError);
    await expect(failure).rejects.toMatchObject({
      status: 502,
      kind: 'server',
      message: 'Algo no ha ido bien por nuestra parte. Inténtalo dentro de un rato.',
    });
  });

  it('does not show the body of a 5xx even when it is JSON', async () => {
    fetchMock.mockResolvedValue(mockResponse({ status: 500, ok: false, json: { error: 'NoMethodError' } }));

    await expect(request('/profiles')).rejects.toMatchObject({ kind: 'server', message: expect.not.stringContaining('NoMethodError') });
  });

  it('types a 404 as http, recognised by isNotFound', async () => {
    fetchMock.mockResolvedValue(mockResponse({ status: 404, ok: false, json: { error: 'No encontrado' } }));

    const error = await request('/plans/1').catch((e: unknown) => e);
    expect(error).toMatchObject({ status: 404, kind: 'http', message: 'No encontrado' });
    expect(isNotFound(error)).toBe(true);
    expect(errorKind(error)).toBe('http');
  });

  it('types a fetch TypeError as offline with status 0', async () => {
    fetchMock.mockRejectedValue(new TypeError('Network request failed'));

    const error = await request('/profiles').catch((e: unknown) => e);
    expect(error).toBeInstanceOf(ApiError);
    expect(error).toMatchObject({ status: 0, kind: 'offline' });
    expect(errorMessage(error)).toMatch(/Comprueba tu conexión/);
    expect(isNotFound(error)).toBe(false);
  });

  describe('timeout', () => {
    beforeEach(() => jest.useFakeTimers());
    afterEach(() => jest.useRealTimers());

    // A fetch that only settles when its signal aborts, like a real hung request.
    function hangingFetch() {
      fetchMock.mockImplementation(
        (_url: string, init: { signal: AbortSignal }) =>
          new Promise((_resolve, reject) => {
            init.signal.addEventListener('abort', () => reject(Object.assign(new Error('aborted'), { name: 'AbortError' })));
          }),
      );
    }

    it('aborts after REQUEST_TIMEOUT_MS and types the error as timeout', async () => {
      hangingFetch();
      const failure = request('/profiles').catch((e: unknown) => e);

      await jest.advanceTimersByTimeAsync(REQUEST_TIMEOUT_MS - 1);
      expect(fetchMock.mock.calls[0][1].signal.aborted).toBe(false);
      await jest.advanceTimersByTimeAsync(1);

      const error = await failure;
      expect(REQUEST_TIMEOUT_MS).toBe(20_000);
      expect(error).toMatchObject({ status: 0, kind: 'timeout', message: expect.stringMatching(/dentro de un rato/) });
    });

    it('takes a custom timeout per request', async () => {
      hangingFetch();
      const failure = request('/profiles', { timeoutMs: 50 }).catch((e: unknown) => e);
      await jest.advanceTimersByTimeAsync(50);

      expect(errorKind(await failure)).toBe('timeout');
    });

    it('clears the timer once the request answers', async () => {
      fetchMock.mockResolvedValue(mockResponse({ json: { ok: true } }));
      await request('/profiles');

      expect(jest.getTimerCount()).toBe(0);
    });

    // Headers arrive but the body stalls: aborting rejects the body read, like
    // a real fetch. It must fail as `timeout`, never resolve as empty data
    // (Hoy would then read "no plan" and offer «Generar mi plan»).
    function stalledBody() {
      fetchMock.mockImplementation((_url: string, init: { signal: AbortSignal }) => {
        const body = new Promise((_resolve, reject) => {
          init.signal.addEventListener('abort', () => reject(Object.assign(new Error('aborted'), { name: 'AbortError' })));
        });
        return Promise.resolve({
          ...mockResponse(),
          json: jest.fn(() => body),
          arrayBuffer: jest.fn(() => body),
        });
      });
    }

    it('fails as timeout when the JSON body stalls, instead of resolving to {}', async () => {
      stalledBody();
      const outcome = request('/plans/training/latest').then(
        (value) => ({ value }),
        (error: unknown) => ({ error }),
      );
      await jest.advanceTimersByTimeAsync(REQUEST_TIMEOUT_MS);

      expect(await outcome).toEqual({ error: expect.objectContaining({ status: 0, kind: 'timeout' }) });
    });

    it('fails as timeout when a binary body stalls', async () => {
      stalledBody();
      const failure = requestBinary('/plans/training/p1/pdf').catch((e: unknown) => e);
      await jest.advanceTimersByTimeAsync(REQUEST_TIMEOUT_MS);

      expect(await failure).toMatchObject({ status: 0, kind: 'timeout' });
    });

    it('clears the timer when the request fails', async () => {
      fetchMock.mockRejectedValueOnce(new TypeError('Network request failed'));
      await request('/profiles').catch(() => undefined);
      fetchMock.mockResolvedValueOnce(mockResponse({ status: 503, json: {} }));
      await request('/profiles').catch(() => undefined);

      expect(jest.getTimerCount()).toBe(0);
    });
  });

  it('counts anything that is not an ApiError as a server error', () => {
    expect(errorKind(new Error('boom'))).toBe('server');
    expect(errorKind(undefined)).toBe('server');
    expect(errorMessage(new Error('boom'))).toMatch(/dentro de un rato/);
  });

  it('sends the device time zone on every request (NUTRI-023)', async () => {
    intlSpy = jest.spyOn(Intl, 'DateTimeFormat').mockReturnValue({
      resolvedOptions: () => ({ timeZone: 'Europe/Madrid' }),
    } as unknown as Intl.DateTimeFormat);
    fetchMock.mockResolvedValue(mockResponse());

    await request('/training-plans');
    await request('/auth/login', { method: 'POST', auth: false });

    expect(fetchMock.mock.calls[0][1].headers['X-Time-Zone']).toBe('Europe/Madrid');
    expect(fetchMock.mock.calls[1][1].headers['X-Time-Zone']).toBe('Europe/Madrid');
  });

  it('omits the time-zone header when the runtime cannot tell the zone', async () => {
    intlSpy = jest.spyOn(Intl, 'DateTimeFormat').mockImplementation(() => {
      throw new Error('no Intl');
    });
    fetchMock.mockResolvedValue(mockResponse());

    await request('/training-plans');

    expect(deviceTimeZone()).toBeNull();
    expect('X-Time-Zone' in fetchMock.mock.calls[0][1].headers).toBe(false);
  });

  describe('requestBinary (NUTRI-039)', () => {
    it('returns the raw body with the same headers and token refresh', async () => {
      const bytes = new Uint8Array([37, 80, 68, 70]).buffer;
      mockGetToken.mockResolvedValue('abc123');
      const res = { ...mockResponse({ authHeader: 'Bearer new-token' }), arrayBuffer: () => Promise.resolve(bytes) };
      fetchMock.mockResolvedValue(res);

      await expect(requestBinary('/plans/pdf')).resolves.toBe(bytes);

      const [url, init] = fetchMock.mock.calls[0];
      expect(url).toMatch(/\/v1\/plans\/pdf$/);
      expect(init.headers.Authorization).toBe('Bearer abc123');
      expect(init.headers['X-Time-Zone']).toBe(deviceTimeZone());
      expect(mockSaveToken).toHaveBeenCalledWith('Bearer new-token');
      expect(res.json).not.toHaveBeenCalled();
    });

    it('throws the JSON error of the API as an ApiError', async () => {
      fetchMock.mockResolvedValue(mockResponse({ status: 422, json: { error: 'Semana vacía' } }));

      const failure = requestBinary('/plans/pdf');
      await expect(failure).rejects.toBeInstanceOf(ApiError);
      await expect(failure).rejects.toMatchObject({ status: 422, message: 'Semana vacía' });
    });
  });
});
