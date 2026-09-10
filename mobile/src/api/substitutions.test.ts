import { substituteExercise, substituteMeal } from './substitutions';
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

describe('substitutions api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue(null);
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('substituteExercise POSTs to /session-exercises/:id/substitute with a flat body', async () => {
    fetchMock.mockResolvedValue(mockResponse({ substitution_id: 's1' }));

    const result = await substituteExercise('se1', { exercise_id: 'e2', reason: 'no_equipment' });

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/session-exercises\/se1\/substitute$/);
    expect(init.method).toBe('POST');
    expect(JSON.parse(init.body)).toEqual({ exercise_id: 'e2', reason: 'no_equipment' });
    expect(result).toEqual({ substitution_id: 's1' });
  });

  it('substituteMeal POSTs to /meals/:id/substitute with a flat body', async () => {
    fetchMock.mockResolvedValue(mockResponse({ substitution_id: 's2' }));

    const result = await substituteMeal('m1', { recipe_id: 'r2' });

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/meals\/m1\/substitute$/);
    expect(init.method).toBe('POST');
    expect(JSON.parse(init.body)).toEqual({ recipe_id: 'r2' });
    expect(result).toEqual({ substitution_id: 's2' });
  });
});
