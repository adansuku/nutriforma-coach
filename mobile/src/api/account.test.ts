import { deleteAccount, exportAccountData } from './account';

jest.mock('./storage', () => ({
  getToken: jest.fn().mockResolvedValue('tok'),
  saveToken: jest.fn(),
}));

describe('account api', () => {
  const fetchMock = jest.fn();
  beforeEach(() => {
    fetchMock.mockReset();
    globalThis.fetch = fetchMock;
  });

  it('GETs the export', async () => {
    fetchMock.mockResolvedValue({ status: 200, ok: true, headers: { get: () => null }, json: async () => ({ exported_at: 'now' }) });

    expect(await exportAccountData()).toEqual({ exported_at: 'now' });
    const [url, options] = fetchMock.mock.calls[0];
    expect(url).toContain('/v1/users/me/export');
    expect(options.method).toBe('GET');
  });

  it('DELETEs the account sending the password', async () => {
    fetchMock.mockResolvedValue({ status: 204, ok: true, headers: { get: () => null } });

    await deleteAccount('secret');

    const [url, options] = fetchMock.mock.calls[0];
    expect(url).toContain('/v1/users/me');
    expect(options.method).toBe('DELETE');
    expect(JSON.parse(options.body)).toEqual({ password: 'secret' });
  });

  it('surfaces the backend error', async () => {
    fetchMock.mockResolvedValue({ status: 422, ok: false, headers: { get: () => null }, json: async () => ({ error: 'Eres el último propietario' }) });

    await expect(deleteAccount('x')).rejects.toThrow('Eres el último propietario');
  });
});
