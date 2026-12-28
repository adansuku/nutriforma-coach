import { requestPasswordReset, resetPassword } from './auth';
import { ApiError } from './client';
import { saveToken } from './storage';

jest.mock('./storage', () => ({
  getToken: jest.fn().mockResolvedValue('tok'),
  saveToken: jest.fn(),
  clearToken: jest.fn(),
}));

const answer = (status: number, body?: unknown) => ({
  status,
  ok: status < 400,
  headers: { get: () => null },
  json: async () => body,
});

describe('password recovery api (NUTRI-033)', () => {
  const fetchMock = jest.fn();
  beforeEach(() => {
    jest.clearAllMocks();
    fetchMock.mockReset();
    globalThis.fetch = fetchMock;
  });

  it('POSTs the email without the session token', async () => {
    fetchMock.mockResolvedValue(answer(202, { message: 'ok' }));

    await expect(requestPasswordReset('ana@x.com')).resolves.toBeUndefined();

    const [url, options] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/auth\/password$/);
    expect(options.method).toBe('POST');
    expect(options.headers.Authorization).toBeUndefined();
    expect(JSON.parse(options.body)).toEqual({ user: { email: 'ana@x.com' } });
  });

  it('PUTs the token and the new password, also without the session token', async () => {
    fetchMock.mockResolvedValue(answer(204));

    await expect(resetPassword('raw-token', 'secret123')).resolves.toBeUndefined();

    const [url, options] = fetchMock.mock.calls[0];
    expect(url).toMatch(/\/v1\/auth\/password$/);
    expect(options.method).toBe('PUT');
    expect(options.headers.Authorization).toBeUndefined();
    expect(JSON.parse(options.body)).toEqual({ user: { reset_password_token: 'raw-token', password: 'secret123' } });
    expect(saveToken).not.toHaveBeenCalled();
  });

  it('surfaces the backend status and message', async () => {
    fetchMock.mockResolvedValueOnce(answer(429, { error: 'Demasiados intentos' }));
    await expect(requestPasswordReset('ana@x.com')).rejects.toMatchObject({ status: 429, message: 'Demasiados intentos' });

    fetchMock.mockResolvedValueOnce(answer(422, { error: 'El enlace no es válido' }));
    await expect(resetPassword('old', 'secret123')).rejects.toBeInstanceOf(ApiError);
  });
});
