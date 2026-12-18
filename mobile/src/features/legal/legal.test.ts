import * as authApi from '@/api/auth';
import * as storage from '@/api/storage';
import { clearAcceptance, DISCLAIMER_VERSION, loadAcceptance, saveAcceptance, syncAcceptance } from './legal';

jest.mock('@/api/storage');
jest.mock('@/api/auth', () => ({ saveDisclaimer: jest.fn() }));

const mockPush = authApi.saveDisclaimer as jest.Mock;
const aUser = { id: 'u1', email: 'a@b.c', name: null, subscription: 'free' as const };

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

  it('pushes the acceptance to the backend when saving, and survives a failure', async () => {
    mockPush.mockRejectedValueOnce(new Error('offline'));
    const result = await saveAcceptance('u1', new Date('2026-12-18T10:00:00Z'));

    expect(mockPush).toHaveBeenCalledWith(result);
    expect(mockSave).toHaveBeenCalled();
  });

  it('removes the stored acceptance of an account', async () => {
    await clearAcceptance('u1');

    expect(storage.removeItem).toHaveBeenCalledWith('nutriforma.disclaimer.u1');
  });
});

describe('syncAcceptance', () => {
  beforeEach(() => jest.clearAllMocks());
  const stored = JSON.stringify({ version: DISCLAIMER_VERSION, accepted_at: '2026-12-18T10:00:00.000Z' });

  it('pushes the local acceptance when the backend has none', async () => {
    mockGet.mockResolvedValue(stored);
    mockPush.mockResolvedValue({ ...aUser, disclaimer_accepted_at: 'x' });

    const result = await syncAcceptance(aUser);

    expect(mockPush).toHaveBeenCalledWith({ version: DISCLAIMER_VERSION, accepted_at: '2026-12-18T10:00:00.000Z' });
    expect(result?.disclaimer_accepted_at).toBe('x');
  });

  it('does nothing when the backend already has it', async () => {
    expect(await syncAcceptance({ ...aUser, disclaimer_version: DISCLAIMER_VERSION, disclaimer_accepted_at: 'y' })).toBeNull();
    expect(mockPush).not.toHaveBeenCalled();
  });

  it('pushes again when the backend only has an older version', async () => {
    mockGet.mockResolvedValue(stored);
    mockPush.mockResolvedValue(aUser);

    await syncAcceptance({ ...aUser, disclaimer_version: DISCLAIMER_VERSION - 1, disclaimer_accepted_at: 'y' });

    expect(mockPush).toHaveBeenCalledTimes(1);
  });

  it('does nothing without a local acceptance', async () => {
    mockGet.mockResolvedValue(null);

    expect(await syncAcceptance(aUser)).toBeNull();
    expect(mockPush).not.toHaveBeenCalled();
  });

  it('never throws when the push fails', async () => {
    mockGet.mockResolvedValue(stored);
    mockPush.mockRejectedValue(new Error('500'));

    expect(await syncAcceptance(aUser)).toBeNull();
  });
});
