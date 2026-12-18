import { request, requestBinary, ApiError, deviceTimeZone } from './client';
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

  it('falls back to a default message when the error body has no error field', async () => {
    fetchMock.mockResolvedValue(mockResponse({ status: 500, ok: false, json: {} }));

    await expect(request('/profiles')).rejects.toMatchObject({ status: 500, message: 'Error de red' });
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
