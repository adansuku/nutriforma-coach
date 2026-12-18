import { getRecipe, listRecipes } from './recipes';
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

describe('recipes api', () => {
  let fetchMock: jest.Mock;

  beforeEach(() => {
    jest.clearAllMocks();
    mockGetToken.mockResolvedValue(null);
    fetchMock = jest.fn();
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });

  it('listRecipes GETs /recipes', async () => {
    const recipe = { id: '1', name: 'Ensalada de pollo', kcal: 420, protein: 35, carbs: 20, fat: 15, tags: ['sin_gluten'] };
    fetchMock.mockResolvedValue(mockResponse([recipe]));

    const result = await listRecipes();

    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/recipes$/);
    expect(result).toEqual([recipe]);
  });

  it('getRecipe GETs /recipes/:id', async () => {
    const detail = { id: '1', name: 'Gachas', base_servings: 2, foods: [], instructions: 'Hervir\nServir' };
    fetchMock.mockResolvedValue(mockResponse(detail));

    const result = await getRecipe('1');

    expect(fetchMock.mock.calls[0][0]).toMatch(/\/v1\/recipes\/1$/);
    expect(result).toEqual(detail);
  });
});
