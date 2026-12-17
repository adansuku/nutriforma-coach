import { ApiError } from './client';
import { listSports } from './sports';
import { getToken } from './storage';

jest.mock('./storage', () => ({
  getToken: jest.fn(),
  saveToken: jest.fn(),
  clearToken: jest.fn(),
}));

const mockGetToken = getToken as jest.Mock;

function mockResponse(json: unknown, status = 200) {
  return {
    status,
    ok: status >= 200 && status < 300,
    headers: { get: () => null },
    json: jest.fn().mockResolvedValue(json),
  };
}

const boxing = {
  key: 'boxing',
  name: 'Boxeo',
  icon: 'hand-left',
  engine_supported: false,
  session_types: [{ key: 'sparring', name: 'Sparring' }],
  metrics: [{ key: 'rounds', name: 'Asaltos' }],
};

describe('sports api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue('tok');
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('listSports GETs /sports with the token and keeps the order', async () => {
    const body = [boxing, { ...boxing, key: 'padel', name: 'Pádel' }];
    fetchMock.mockResolvedValue(mockResponse(body));

    const result = await listSports();

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/sports$/);
    expect(init.method).toBe('GET');
    expect(init.headers.Authorization).toBe('Bearer tok');
    expect(result).toEqual(body);
  });

  it('rejects with ApiError on failure', async () => {
    fetchMock.mockResolvedValue(mockResponse({ error: 'boom' }, 500));

    await expect(listSports()).rejects.toEqual(expect.any(ApiError));
  });
});
