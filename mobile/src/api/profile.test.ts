import { updateMealTimes } from './profile';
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

describe('profile api: meal times (NUTRI-023)', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue(null);
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('PUTs only meal_times, wrapped under profile:', async () => {
    const profile = { id: 'p1', meal_times: { breakfast: '07:30', lunch: '14:00', snack: '17:30', dinner: '21:00' } };
    fetchMock.mockResolvedValue(mockResponse(profile));

    const result = await updateMealTimes({ breakfast: '07:30' });

    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/profiles$/);
    expect(init.method).toBe('PUT');
    expect(JSON.parse(init.body)).toEqual({ profile: { meal_times: { breakfast: '07:30' } } });
    expect(result).toEqual(profile);
  });

  it('rejects with the translated backend message on a 422', async () => {
    fetchMock.mockResolvedValue(mockResponse({ error: 'El horario de comidas no es válido' }, 422));

    await expect(updateMealTimes({ dinner: '25:00' })).rejects.toMatchObject({
      status: 422,
      message: 'El horario de comidas no es válido',
    });
  });
});
