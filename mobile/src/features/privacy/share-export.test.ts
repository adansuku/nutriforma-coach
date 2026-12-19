import * as Sharing from 'expo-sharing';
import { Platform } from 'react-native';
import { clearExports, exportFilename, shareExport, shareFile } from './share-export';

const mockWrite = jest.fn();
const mockCreate = jest.fn();
const mockDelete = jest.fn();

jest.mock('expo-sharing', () => ({ shareAsync: jest.fn().mockResolvedValue(undefined) }));
jest.mock('expo-file-system', () => ({
  Paths: { cache: 'file:///cache' },
  Directory: class {
    uri: string;
    exists = true;
    constructor(...parts: string[]) {
      this.uri = parts.join('/');
    }
    create = mockCreate;
    delete = mockDelete;
  },
  File: class {
    uri: string;
    constructor(dir: { uri: string }, name: string) {
      this.uri = `${dir.uri}/${name}`;
    }
    write = mockWrite;
  },
}));

describe('share export', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    Object.defineProperty(Platform, 'OS', { value: 'ios', configurable: true });
  });

  it('names the file after the export date', () => {
    expect(exportFilename({ exported_at: '2026-12-18T10:00:00Z' })).toBe('nutriforma-2026-12-18.json');
  });

  it('writes the JSON to a file and opens the share sheet with it on native', async () => {
    const data = { exported_at: '2026-12-18T10:00:00Z', user: { id: 1 } };

    await shareExport(data, 'Mis datos');

    expect(mockWrite).toHaveBeenCalledWith(JSON.stringify(data, null, 2));
    expect(Sharing.shareAsync).toHaveBeenCalledWith(
      'file:///cache/data-export/nutriforma-2026-12-18.json',
      expect.objectContaining({ dialogTitle: 'Mis datos', mimeType: 'application/json' }),
    );
  });

  it('shares a PDF as bytes with its own type (NUTRI-039)', async () => {
    const content = new Uint8Array([37, 80, 68, 70]);

    await shareFile({ filename: 'plan.pdf', content, title: 'Mi semana', mimeType: 'application/pdf', UTI: 'com.adobe.pdf' });

    expect(mockWrite).toHaveBeenCalledWith(content);
    expect(Sharing.shareAsync).toHaveBeenCalledWith('file:///cache/data-export/plan.pdf', {
      dialogTitle: 'Mi semana',
      mimeType: 'application/pdf',
      UTI: 'com.adobe.pdf',
    });
  });

  it('wipes the previous export before writing a new one', async () => {
    await shareExport({}, 'Mis datos');

    expect(mockDelete.mock.invocationCallOrder[0]).toBeLessThan(mockWrite.mock.invocationCallOrder[0]);
  });

  it('never throws when the cache cannot be cleared', () => {
    mockDelete.mockImplementationOnce(() => {
      throw new Error('denied');
    });

    expect(() => clearExports()).not.toThrow();
  });
});
