import { listExercises } from './exercises';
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

describe('exercises api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue(null);
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('listExercises GETs /exercises with no query string when no params given', async () => {
    const exercise = {
      id: '1', name: 'Sentadilla', type: 'strength', muscle_group: 'legs',
      equipment: 'gym', sport: null, level: 'beginner', metrics: ['sets', 'reps'], video_url: null, image_url: null,
    };
    fetchMock.mockResolvedValue(mockResponse([exercise]));

    const result = await listExercises();

    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/exercises$/);
    expect(result).toEqual([exercise]);
  });

  it('listExercises builds a query string from muscle_group', async () => {
    fetchMock.mockResolvedValue(mockResponse([]));

    await listExercises({ muscle_group: 'legs' });

    const [url] = fetchMock.mock.calls[0];
    expect(url).toContain('/v1/exercises?');
    expect(url).toContain('muscle_group=legs');
  });
});
