import {
  createMemberInvitation,
  getOrganization,
  listMemberInvitations,
  listMemberships,
  listOrganizations,
  removeMembership,
  revokeMemberInvitation,
  updateMembershipRole,
} from './organizations';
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

const organization = { id: 'o1', name: 'Ana Training', role: 'owner', created_at: '2026-12-01T10:00:00Z' };
const membership = {
  id: 'm1',
  organization_id: 'o1',
  role: 'coach',
  user: { id: 'u2', name: 'Bea', email: 'bea@x.com' },
  created_at: '2026-12-02T10:00:00Z',
};
const invitation = {
  id: 'i1',
  organization_id: 'o1',
  email: 'carla@x.com',
  role: 'assistant',
  status: 'pending',
  token: 'tok-123',
  expires_at: '2026-12-24T10:00:00Z',
  invited_by_id: 'u1',
  created_at: '2026-12-17T10:00:00Z',
};

describe('organizations api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue('tok');
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('listOrganizations GETs /organizations with the token', async () => {
    fetchMock.mockResolvedValue(mockResponse([organization]));

    const result = await listOrganizations();

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/organizations$/);
    expect(init.method).toBe('GET');
    expect(init.headers.Authorization).toBe('Bearer tok');
    expect(result).toEqual([organization]);
  });

  it('getOrganization GETs one organization', async () => {
    fetchMock.mockResolvedValue(mockResponse(organization));

    expect(await getOrganization('o1')).toEqual(organization);
    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/organizations\/o1$/);
  });

  it('listMemberships GETs the members', async () => {
    fetchMock.mockResolvedValue(mockResponse([membership]));

    expect(await listMemberships('o1')).toEqual([membership]);
    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/organizations\/o1\/memberships$/);
  });

  it('updateMembershipRole PATCHes the role nested under membership', async () => {
    fetchMock.mockResolvedValue(mockResponse({ ...membership, role: 'assistant' }));

    const result = await updateMembershipRole('o1', 'm1', 'assistant');

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/organizations\/o1\/memberships\/m1$/);
    expect(init.method).toBe('PATCH');
    expect(JSON.parse(init.body)).toEqual({ membership: { role: 'assistant' } });
    expect(result.role).toBe('assistant');
  });

  it('updateMembershipRole surfaces the backend 422 message', async () => {
    fetchMock.mockResolvedValue(mockResponse({ error: 'La organización debe tener al menos un propietario' }, 422));

    await expect(updateMembershipRole('o1', 'm1', 'coach')).rejects.toMatchObject({
      status: 422,
      message: 'La organización debe tener al menos un propietario',
    });
  });

  it('removeMembership DELETEs the membership', async () => {
    fetchMock.mockResolvedValue(mockResponse(null, 204));

    await removeMembership('o1', 'm1');

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/organizations\/o1\/memberships\/m1$/);
    expect(init.method).toBe('DELETE');
  });

  it('listMemberInvitations GETs the pending invitations', async () => {
    fetchMock.mockResolvedValue(mockResponse([invitation]));

    expect(await listMemberInvitations('o1')).toEqual([invitation]);
    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/organizations\/o1\/invitations$/);
  });

  it('createMemberInvitation POSTs email and role nested under invitation', async () => {
    fetchMock.mockResolvedValue(mockResponse(invitation, 201));

    const result = await createMemberInvitation('o1', { email: 'carla@x.com', role: 'assistant' });

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/organizations\/o1\/invitations$/);
    expect(init.method).toBe('POST');
    expect(JSON.parse(init.body)).toEqual({ invitation: { email: 'carla@x.com', role: 'assistant' } });
    expect(result.token).toBe('tok-123');
  });

  it('revokeMemberInvitation DELETEs the invitation', async () => {
    fetchMock.mockResolvedValue(mockResponse(null, 204));

    await revokeMemberInvitation('o1', 'i1');

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/organizations\/o1\/invitations\/i1$/);
    expect(init.method).toBe('DELETE');
  });
});
