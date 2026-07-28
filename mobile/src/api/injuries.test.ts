import { listInjuries, createInjury, deleteInjury } from './injuries';
import { getToken } from './storage';

jest.mock('./storage', () => ({
  getToken: jest.fn(),
  saveToken: jest.fn(),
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

describe('injuries api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue(null);
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('listInjuries GETs /profiles/injuries', async () => {
    const injury = { id: '1', profile_id: 'p1', area: 'rodilla', note: null };
    fetchMock.mockResolvedValue(mockResponse([injury]));

    const result = await listInjuries();

    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/profiles\/injuries$/);
    expect(result).toEqual([injury]);
  });

  it('createInjury POSTs to /profiles/injuries wrapped under injury:', async () => {
    const created = { id: '1', profile_id: 'p1', area: 'rodilla', note: 'molestia leve' };
    fetchMock.mockResolvedValue(mockResponse(created, 201));

    const input = { area: 'rodilla', note: 'molestia leve' };
    const result = await createInjury(input);

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/profiles\/injuries$/);
    expect(init.method).toBe('POST');
    expect(JSON.parse(init.body)).toEqual({ injury: input });
    expect(result).toEqual(created);
  });

  it('deleteInjury DELETEs /profiles/injuries/:id', async () => {
    fetchMock.mockResolvedValue(mockResponse(null, 204));

    await deleteInjury('1');

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/profiles\/injuries\/1$/);
    expect(init.method).toBe('DELETE');
  });
});
