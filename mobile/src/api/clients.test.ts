import { archiveClient, getClient, getClientOverview, inviteClient, listClients } from './clients';
import { getDashboard } from './dashboard';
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

const invited = {
  id: 'cc1',
  organization_id: 'o1',
  status: 'invited',
  coach: { id: 'u1', name: 'Ana', email: 'ana@x.com' },
  client: null,
  email: null,
  code: 'K7PX9QAM',
  invite_url: 'nutriforma://join/K7PX9QAM',
  expires_at: '2026-12-24T10:00:00Z',
  expired: false,
  engine_plans: false,
  assistant_ids: [],
  accepted_at: null,
  archived_at: null,
  created_at: '2026-12-17T10:00:00Z',
};

describe('clients api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue('tok');
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('listClients GETs the default list without a status filter', async () => {
    fetchMock.mockResolvedValue(mockResponse([invited]));

    expect(await listClients('o1')).toEqual([invited]);
    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/organizations\/o1\/clients$/);
  });

  it('listClients sends the statuses as a comma-separated filter', async () => {
    fetchMock.mockResolvedValue(mockResponse([]));

    await listClients('o1', ['archived']);
    await listClients('o1', ['invited', 'active']);

    expect(fetchMock.mock.calls[0][0]).toMatch(/\/clients\?status=archived$/);
    expect(fetchMock.mock.calls[1][0]).toMatch(/\/clients\?status=invited,active$/);
  });

  it('inviteClient POSTs a flat email when given', async () => {
    fetchMock.mockResolvedValue(mockResponse({ ...invited, email: 'luis@x.com' }, 201));

    const result = await inviteClient('o1', { email: '  luis@x.com ' });

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/organizations\/o1\/clients$/);
    expect(init.method).toBe('POST');
    expect(JSON.parse(init.body)).toEqual({ email: 'luis@x.com' });
    expect(result.code).toBe('K7PX9QAM');
  });

  it('inviteClient without email creates a code-only invitation', async () => {
    fetchMock.mockResolvedValue(mockResponse(invited, 201));

    await inviteClient('o1', { email: '  ' });
    await inviteClient('o1');

    expect(JSON.parse(fetchMock.mock.calls[0][1].body)).toEqual({});
    expect(JSON.parse(fetchMock.mock.calls[1][1].body)).toEqual({});
  });

  it('inviteClient surfaces the backend 422 message', async () => {
    fetchMock.mockResolvedValue(mockResponse({ error: 'Ese email ya es de un cliente de la organización' }, 422));

    await expect(inviteClient('o1', { email: 'luis@x.com' })).rejects.toMatchObject({
      status: 422,
      message: 'Ese email ya es de un cliente de la organización',
    });
  });

  it('getClient GETs one link', async () => {
    fetchMock.mockResolvedValue(mockResponse(invited));

    expect(await getClient('o1', 'cc1')).toEqual(invited);
    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/organizations\/o1\/clients\/cc1$/);
  });

  it('archiveClient POSTs to /archive', async () => {
    fetchMock.mockResolvedValue(mockResponse({ ...invited, status: 'archived' }));

    const result = await archiveClient('o1', 'cc1');

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/organizations\/o1\/clients\/cc1\/archive$/);
    expect(init.method).toBe('POST');
    expect(result.status).toBe('archived');
  });

  it('getClientOverview GETs the overview', async () => {
    const overview = {
      client: invited,
      profile: null,
      goals: [],
      injuries: [],
      checkins: [],
      progress: { weight: [], adherence: [], performance: [], energy: [] },
      plans: { training: null, nutrition: null },
    };
    fetchMock.mockResolvedValue(mockResponse(overview));

    expect(await getClientOverview('o1', 'cc1')).toEqual(overview);
    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/organizations\/o1\/clients\/cc1\/overview$/);
  });

  it('getClientOverview rejects with 404 for a client out of reach', async () => {
    fetchMock.mockResolvedValue(mockResponse({ error: 'No encontrado' }, 404));

    await expect(getClientOverview('o1', 'nope')).rejects.toMatchObject({ status: 404 });
  });
});

describe('dashboard api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue('tok');
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('getDashboard GETs the organization dashboard', async () => {
    const dashboard = {
      organization_id: 'o1',
      counts: { active_clients: 3, invited_clients: 1 },
      pending_checkins: [],
      skipped_sessions: [],
      alerts: [{ kind: 'injury', coach_client_id: 'cc2', client_name: 'Luis', date: '2026-12-16', detail: 'rodilla' }],
    };
    fetchMock.mockResolvedValue(mockResponse(dashboard));

    const result = await getDashboard('o1');

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/organizations\/o1\/dashboard$/);
    expect(init.headers.Authorization).toBe('Bearer tok');
    expect(result).toEqual(dashboard);
  });
});
