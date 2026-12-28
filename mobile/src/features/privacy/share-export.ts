import { Directory, File, Paths } from 'expo-file-system';
import * as Sharing from 'expo-sharing';
import { Platform } from 'react-native';
import type { AccountExport } from '@/api/account';

export function exportFilename(data: AccountExport, now: Date = new Date()): string {
  const stamp = (data.exported_at ?? now.toISOString()).slice(0, 10);

  return `nutriforma-${stamp}.json`;
}

// Own cache folder, so the personal data in it can be wiped as a whole.
const exportDir = () => new Directory(Paths.cache, 'data-export');

// Removes the exported files left on the device. Never throws.
export function clearExports(): void {
  if (Platform.OS === 'web') return;
  try {
    const dir = exportDir();
    if (dir.exists) dir.delete();
  } catch {
    // The system clears the cache folder anyway.
  }
}

/** Downloads a URL (an object URL too) under the given name. Web only. */
export function downloadUrl(url: string, filename: string): void {
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  link.remove();
}

type SharedFile = { filename: string; content: string | Uint8Array; title: string; mimeType: string; UTI: string };

// Writes a file to the export folder and opens the share sheet with it. Native
// only. The file stays until the next one because the receiving app may still
// be reading it when the sheet closes.
export async function shareFile({ filename, content, title, mimeType, UTI }: SharedFile): Promise<void> {
  clearExports();
  const dir = exportDir();
  dir.create({ intermediates: true, idempotent: true });
  const file = new File(dir, filename);
  file.write(content);
  await Sharing.shareAsync(file.uri, { dialogTitle: title, mimeType, UTI });
}

// Hands the JSON to the user as a file: a download on web, the share sheet on
// native. Not shared as text: Android crashes on messages of about 1 MB, which
// a few months of plans reach.
export async function shareExport(data: AccountExport, title: string): Promise<void> {
  const json = JSON.stringify(data, null, 2);
  const filename = exportFilename(data);

  if (Platform.OS === 'web') {
    const url = URL.createObjectURL(new Blob([json], { type: 'application/json' }));
    downloadUrl(url, filename);
    URL.revokeObjectURL(url);

    return;
  }

  await shareFile({ filename, content: json, title, mimeType: 'application/json', UTI: 'public.json' });
}
