import { listNotices, markAllRead, markRead } from './notices';
import { getToken } from './storage';

jest.mock('./storage', () => ({
  getToken: jest.fn(),
  saveToken: jest.fn(),
}));

function mockResponse(json: unknown, status = 200) {
  return {
    status,
    ok: status >= 200 && status < 300,
    headers: { get: () => null },
    json: jest.fn().mockResolvedValue(json),
  };
}

describe('notices api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    (getToken as jest.Mock).mockResolvedValue(null);
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('listNotices GETs /notices', async () => {
    const body = {
      unread_count: 1,
      notices: [{ id: 'n1', kind: 'plan_generated', payload: { week: 2 }, read_at: null, created_at: '2026-12-18T10:00:00Z' }],
    };
    fetchMock.mockResolvedValue(mockResponse(body));

    expect(await listNotices()).toEqual(body);
    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/notices$/);
    expect(init.method).toBe('GET');
  });

  it('markRead PUTs /notices/:id/read', async () => {
    fetchMock.mockResolvedValue(mockResponse({}));
    await markRead('n1');

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/notices\/n1\/read$/);
    expect(init.method).toBe('PUT');
  });

  it('markAllRead PUTs /notices/read_all', async () => {
    fetchMock.mockResolvedValue(mockResponse({}));
    await markAllRead();

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/notices\/read_all$/);
    expect(init.method).toBe('PUT');
  });
});
