import { getNotificationPreferences, updateNotificationPreferences } from './notification-preferences';
import { getToken } from './storage';

jest.mock('./storage', () => ({ getToken: jest.fn(), saveToken: jest.fn() }));

function mockResponse(json: unknown, status = 200) {
  return { status, ok: status >= 200 && status < 300, headers: { get: () => null }, json: jest.fn().mockResolvedValue(json) };
}

describe('notification preferences api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    (getToken as jest.Mock).mockResolvedValue(null);
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('GETs /notification_preferences', async () => {
    const body = { preferences: [{ kind: 'plan_generated', channels: { in_app: true, email: false, push: false } }] };
    fetchMock.mockResolvedValue(mockResponse(body));

    expect(await getNotificationPreferences()).toEqual(body);
    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/notification_preferences$/);
    expect(init.method).toBe('GET');
  });

  it('PUTs the changed preferences', async () => {
    fetchMock.mockResolvedValue(mockResponse({ preferences: [] }));

    await updateNotificationPreferences([{ kind: 'plan_generated', channel: 'email', enabled: true }]);
    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/notification_preferences$/);
    expect(init.method).toBe('PUT');
    expect(JSON.parse(init.body)).toEqual({ preferences: [{ kind: 'plan_generated', channel: 'email', enabled: true }] });
  });
});
