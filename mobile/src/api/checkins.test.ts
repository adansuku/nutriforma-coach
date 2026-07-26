import { prepareCheckin, createCheckin, listCheckins, listAdjustments } from './checkins';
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

describe('checkins api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue(null);
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('prepareCheckin GETs /checkins/prepare', async () => {
    fetchMock.mockResolvedValue(
      mockResponse({ week: 3, weight: 78.4, workouts_done: null, workouts_planned: 4 }),
    );
    const result = await prepareCheckin();

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/checkins\/prepare$/);
    expect(init.method).toBe('GET');
    expect(result).toEqual({ week: 3, weight: 78.4, workouts_done: null, workouts_planned: 4 });
  });

  it('createCheckin POSTs to /checkins wrapped under checkin: and returns checkin+adjustment', async () => {
    const checkin = { id: '1', week: 3 };
    const adjustment = { id: 'a1', checkin_id: '1', rule: 'R1', delta_kcal: -8, delta_volume: 0, notes: 'texto', date: null };
    fetchMock.mockResolvedValue(mockResponse({ checkin, adjustment }));

    const input = { week: 3, energy: 3, hunger: 2, sleep: 4, adherence: 5 };
    const result = await createCheckin(input);

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/checkins$/);
    expect(init.method).toBe('POST');
    expect(JSON.parse(init.body)).toEqual({ checkin: input });
    expect(result).toEqual({ checkin, adjustment });
  });

  it('createCheckin returns adjustment: null when no rule applied', async () => {
    const checkin = { id: '2', week: 4 };
    fetchMock.mockResolvedValue(mockResponse({ checkin, adjustment: null }));

    const result = await createCheckin({ week: 4 });

    expect(result.adjustment).toBeNull();
  });

  it('listCheckins GETs /checkins', async () => {
    fetchMock.mockResolvedValue(mockResponse([{ id: '1', week: 3 }]));
    const result = await listCheckins();

    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/checkins$/);
    expect(result).toEqual([{ id: '1', week: 3 }]);
  });

  it('listAdjustments GETs /adjustments', async () => {
    fetchMock.mockResolvedValue(mockResponse([{ id: 'a1', rule: 'R1' }]));
    const result = await listAdjustments();

    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/adjustments$/);
    expect(result).toEqual([{ id: 'a1', rule: 'R1' }]);
  });
});
