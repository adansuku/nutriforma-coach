import { getConversation, listMessages, markConversationRead, sendMessage } from './messages';

jest.mock('./storage', () => ({ getToken: jest.fn().mockResolvedValue(null), saveToken: jest.fn() }));

function mockResponse(json: unknown, status = 200) {
  return { status, ok: status < 300, headers: { get: () => null }, json: jest.fn().mockResolvedValue(json) };
}

describe('messages api', () => {
  let fetchMock: jest.Mock;
  beforeEach(() => {
    fetchMock = jest.fn().mockResolvedValue(mockResponse({}));
    globalThis.fetch = fetchMock as unknown as typeof fetch;
  });
  const call = () => fetchMock.mock.calls[0] as [string, RequestInit];

  it('GETs the conversation', async () => {
    await getConversation();
    expect(call()[0]).toMatch(/\/v1\/conversation$/);
  });

  it('lists with an encoded after cursor and a limit', async () => {
    await listMessages({ after: '2026-12-18T10:00:00.123456+01:00', limit: 20 });
    expect(call()[0]).toMatch(/\/v1\/conversation\/messages\?after=2026-12-18T10%3A00%3A00\.123456%2B01%3A00&limit=20$/);
  });

  it('lists without params', async () => {
    await listMessages();
    expect(call()[0]).toMatch(/\/v1\/conversation\/messages$/);
  });

  it('POSTs the body and PUTs read', async () => {
    await sendMessage('Hola');
    expect(call()[1].method).toBe('POST');
    expect(JSON.parse(call()[1].body as string)).toEqual({ body: 'Hola' });
    fetchMock.mockClear();
    await markConversationRead();
    expect(call()[0]).toMatch(/\/v1\/conversation\/read$/);
    expect(call()[1].method).toBe('PUT');
  });
});
