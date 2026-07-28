import { listMeasurements, createMeasurement, getProgress } from './measurements';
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

describe('measurements api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue(null);
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('listMeasurements GETs /measurements', async () => {
    const measurement = {
      id: '1', date: '2026-01-12', weight: 78.4, body_fat_pct: null, measurements: null, photo_url: null,
    };
    fetchMock.mockResolvedValue(mockResponse([measurement]));

    const result = await listMeasurements();

    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/measurements$/);
    expect(result).toEqual([measurement]);
  });

  it('createMeasurement POSTs to /measurements wrapped under measurement:', async () => {
    const created = {
      id: '1', date: '2026-01-12', weight: 79.0, body_fat_pct: null, measurements: null, photo_url: null,
    };
    fetchMock.mockResolvedValue(mockResponse(created, 201));

    const input = { date: '2026-01-12', weight: 79.0 };
    const result = await createMeasurement(input);

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/measurements$/);
    expect(init.method).toBe('POST');
    expect(JSON.parse(init.body)).toEqual({ measurement: input });
    expect(result).toEqual(created);
  });

  it('getProgress GETs /progress with no query string when no params given', async () => {
    const series = { weight: [], adherence: [], performance: [], energy: [] };
    fetchMock.mockResolvedValue(mockResponse(series));

    const result = await getProgress();

    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/progress$/);
    expect(result).toEqual(series);
  });

  it('getProgress builds a query string from from/to params', async () => {
    fetchMock.mockResolvedValue(mockResponse({ weight: [], adherence: [], performance: [], energy: [] }));

    await getProgress({ from: '2026-01-01', to: '2026-03-01' });

    const [url] = fetchMock.mock.calls[0];
    expect(url).toContain('/v1/progress?');
    expect(url).toContain('from=2026-01-01');
    expect(url).toContain('to=2026-03-01');
  });
});
