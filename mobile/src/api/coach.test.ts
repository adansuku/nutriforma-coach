import { acceptClientInvitation, getCoach, previewClientInvitation, unlinkCoach } from './coach';
import { register } from './auth';
import { ApiError } from './client';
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

const coachLink = {
  id: 'cc1',
  coach_name: 'Ana',
  organization_name: 'Ana Training',
  engine_plans: false,
  since: '2026-12-01T10:00:00Z',
};

describe('coach api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue('tok');
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('getCoach GETs /coach with the token', async () => {
    const body = {
      coach: coachLink,
      pending_invitations: [],
    };
    fetchMock.mockResolvedValue(mockResponse(body));

    const result = await getCoach();

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/coach$/);
    expect(init.method).toBe('GET');
    expect(init.headers.Authorization).toBe('Bearer tok');
    expect(result).toEqual(body);
  });

  it('getCoach defaults missing fields to an unlinked state', async () => {
    fetchMock.mockResolvedValue(mockResponse({}));

    expect(await getCoach()).toEqual({ coach: null, pending_invitations: [] });
  });

  it('unlinkCoach DELETEs /coach', async () => {
    fetchMock.mockResolvedValue(mockResponse(null, 204));

    await unlinkCoach();

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/coach$/);
    expect(init.method).toBe('DELETE');
  });

  it('previewClientInvitation GETs the public preview without a token when logged out', async () => {
    mockGetToken.mockResolvedValue(null);
    const preview = {
      coach_name: 'Ana',
      organization_name: 'Ana Training',
      email: null,
      status: 'invited',
      expires_at: '2026-12-23T10:00:00Z',
      viewer_relation: null,
    };
    fetchMock.mockResolvedValue(mockResponse(preview));

    const result = await previewClientInvitation('K7PX9QAM');

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/client-invitations\/K7PX9QAM$/);
    expect(init.headers.Authorization).toBeUndefined();
    expect(result).toEqual(preview);
  });

  it('previewClientInvitation sends the JWT when there is a session', async () => {
    mockGetToken.mockResolvedValue('jwt-token');
    fetchMock.mockResolvedValue(mockResponse({ viewer_relation: 'own' }));

    const result = await previewClientInvitation('K7PX9QAM');

    expect(fetchMock.mock.calls[0][1].headers.Authorization).toBe('Bearer jwt-token');
    expect(result.viewer_relation).toBe('own');
  });

  it('previewClientInvitation surfaces a 404 as ApiError', async () => {
    fetchMock.mockResolvedValue(mockResponse({ error: 'No encontrado' }, 404));

    await expect(previewClientInvitation('NOPE2345')).rejects.toEqual(expect.any(ApiError));
  });

  it('acceptClientInvitation POSTs to /accept and returns the coach link', async () => {
    fetchMock.mockResolvedValue(mockResponse({ coach: coachLink }, 201));

    const result = await acceptClientInvitation('K7PX9QAM');

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/client-invitations\/K7PX9QAM\/accept$/);
    expect(init.method).toBe('POST');
    expect(result).toEqual(coachLink);
  });

  it('acceptClientInvitation rejects with the API message on 422', async () => {
    fetchMock.mockResolvedValue(mockResponse({ error: 'La invitación ha caducado' }, 422));

    await expect(acceptClientInvitation('K7PX9QAM')).rejects.toMatchObject({
      status: 422,
      message: 'La invitación ha caducado',
    });
  });
});

describe('register with an invitation code', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    fetchMock = jest.fn().mockResolvedValue(
      mockResponse({ user: { id: 'u1', email: 'a@b.c', name: 'Luis', subscription: 'free', coach: coachLink } }, 201),
    );
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('sends invitation_code inside user when given', async () => {
    const user = await register('a@b.c', 'secret123', 'Luis', 'K7PX9QAM');

    const body = JSON.parse(fetchMock.mock.calls[0][1].body);
    expect(body).toEqual({
      user: { email: 'a@b.c', password: 'secret123', name: 'Luis', consent: true, invitation_code: 'K7PX9QAM' },
    });
    expect(user.coach).toEqual(coachLink);
  });

  it('omits invitation_code without a code', async () => {
    await register('a@b.c', 'secret123', 'Luis');

    const body = JSON.parse(fetchMock.mock.calls[0][1].body);
    expect(body.user).not.toHaveProperty('invitation_code');
    expect(body.user.consent).toBe(true);
  });
});
