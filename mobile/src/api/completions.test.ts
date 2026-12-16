import {
  completeExercise,
  completeMeal,
  completeSession,
  uncompleteExercise,
  uncompleteMeal,
  uncompleteSession,
} from './completions';
import { ApiError } from './client';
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

const intake = {
  day: 1,
  consumed: { kcal: 1240, protein: 80, carbs: 120, fat: 40 },
  target: { kcal: 2350, protein: 150, carbs: 240, fat: 70 },
};

describe('completions api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue('tok');
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it.each([
    ['completeExercise', 'PUT', completeExercise, /\/v1\/session-exercises\/se1\/completion$/],
    ['uncompleteExercise', 'DELETE', uncompleteExercise, /\/v1\/session-exercises\/se1\/completion$/],
  ] as const)('%s sends %s to the exercise completion', async (_name, method, call, url) => {
    const payload = {
      session_exercise_id: 'se1',
      completed: method === 'PUT',
      completed_at: method === 'PUT' ? '2026-12-16T10:00:00Z' : null,
      session: { id: 's1', completed: false, completed_at: null },
    };
    fetchMock.mockResolvedValue(mockResponse(payload));

    const result = await call('se1');

    const [calledUrl, init] = fetchMock.mock.calls[0];
    expect(calledUrl).toMatch(url);
    expect(init.method).toBe(method);
    expect(init.body).toBeUndefined();
    expect(init.headers.Authorization).toBe('Bearer tok');
    expect(result).toEqual(payload);
  });

  it.each([
    ['completeSession', 'PUT', completeSession],
    ['uncompleteSession', 'DELETE', uncompleteSession],
  ] as const)('%s sends %s to the session completion', async (_name, method, call) => {
    const payload = { session_id: 's1', completed: method === 'PUT', completed_at: null };
    fetchMock.mockResolvedValue(mockResponse(payload));

    const result = await call('s1');

    const [calledUrl, init] = fetchMock.mock.calls[0];
    expect(calledUrl).toMatch(/\/v1\/sessions\/s1\/completion$/);
    expect(init.method).toBe(method);
    expect(result).toEqual(payload);
  });

  it.each([
    ['completeMeal', 'PUT', completeMeal],
    ['uncompleteMeal', 'DELETE', uncompleteMeal],
  ] as const)('%s sends %s to the meal completion and returns the day intake', async (_name, method, call) => {
    const payload = { meal_id: 'm1', completed: method === 'PUT', completed_at: null, intake };
    fetchMock.mockResolvedValue(mockResponse(payload));

    const result = await call('m1');

    const [calledUrl, init] = fetchMock.mock.calls[0];
    expect(calledUrl).toMatch(/\/v1\/meals\/m1\/completion$/);
    expect(init.method).toBe(method);
    expect(result.intake).toEqual(intake);
  });

  it('surfaces a 404 for a row that is not the user\'s', async () => {
    fetchMock.mockResolvedValue(mockResponse({ error: 'No encontrado' }, 404));

    await expect(completeMeal('foreign')).rejects.toEqual(new ApiError(404, 'No encontrado'));
  });
});
