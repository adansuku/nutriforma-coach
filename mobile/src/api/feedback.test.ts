import { deleteSessionFeedback, saveSessionFeedback } from './feedback';

jest.mock('./storage', () => ({
  getToken: jest.fn().mockResolvedValue('tok'),
  saveToken: jest.fn(),
}));

describe('session feedback api', () => {
  const fetchMock = jest.fn();

  beforeEach(() => {
    fetchMock.mockResolvedValue({
      status: 200,
      ok: true,
      headers: { get: () => null },
      json: jest.fn().mockResolvedValue({ session_id: 's1' }),
    });
    globalThis.fetch = fetchMock;
  });

  it('PUTs the status, effort and comment', async () => {
    await saveSessionFeedback('s1', { status: 'done', rpe: 7, comment: null });

    const [url, options] = fetchMock.mock.calls[0];
    expect(url).toContain('/v1/sessions/s1/feedback');
    expect(options.method).toBe('PUT');
    expect(JSON.parse(options.body)).toEqual({ status: 'done', rpe: 7, comment: null });
  });

  it('DELETEs to go back to pending', async () => {
    await deleteSessionFeedback('s1');

    expect(fetchMock.mock.calls[1][1].method).toBe('DELETE');
  });
});
