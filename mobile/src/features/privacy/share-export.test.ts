import { Platform, Share } from 'react-native';
import { exportFilename, shareExport } from './share-export';

describe('share export', () => {
  it('names the file after the export date', () => {
    expect(exportFilename({ exported_at: '2026-12-18T10:00:00Z' })).toBe('nutriforma-2026-12-18.json');
  });

  it('opens the share sheet with the JSON on native', async () => {
    Object.defineProperty(Platform, 'OS', { value: 'ios', configurable: true });
    const spy = jest.spyOn(Share, 'share').mockResolvedValue({ action: 'sharedAction' } as never);

    await shareExport({ user: { id: 1 } }, 'Mis datos');

    expect(spy).toHaveBeenCalledWith({ title: 'Mis datos', message: JSON.stringify({ user: { id: 1 } }, null, 2) });
  });
});
