import * as storage from '@/api/storage';
import { DISCLAIMER_VERSION, loadAcceptance, saveAcceptance } from './legal';

jest.mock('@/api/storage');

const mockGet = storage.getItem as jest.Mock;
const mockSave = storage.saveItem as jest.Mock;

describe('disclaimer acceptance', () => {
  beforeEach(() => jest.clearAllMocks());

  it('stores the version and time per account', async () => {
    const result = await saveAcceptance('u1', new Date('2026-12-18T10:00:00Z'));

    expect(result).toEqual({ version: DISCLAIMER_VERSION, accepted_at: '2026-12-18T10:00:00.000Z' });
    expect(mockSave).toHaveBeenCalledWith('nutriforma.disclaimer.u1', JSON.stringify(result));
  });

  it('loads a stored acceptance of the current version', async () => {
    mockGet.mockResolvedValue(JSON.stringify({ version: DISCLAIMER_VERSION, accepted_at: 'x' }));

    expect(await loadAcceptance('u1')).toEqual({ version: DISCLAIMER_VERSION, accepted_at: 'x' });
  });

  it.each([
    ['nothing stored', null],
    ['an older version', JSON.stringify({ version: 0, accepted_at: 'x' })],
    ['corrupt data', '{oops'],
  ])('asks again when there is %s', async (_c, raw) => {
    mockGet.mockResolvedValue(raw);

    expect(await loadAcceptance('u1')).toBeNull();
  });
});
