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

// Hands the JSON to the user as a file: a download on web, the share sheet on
// native. Not shared as text: Android crashes on messages of about 1 MB, which
// a few months of plans reach. The file stays until the next export because
// the receiving app may still be reading it when the sheet closes.
export async function shareExport(data: AccountExport, title: string): Promise<void> {
  const json = JSON.stringify(data, null, 2);

  if (Platform.OS === 'web') {
    const url = URL.createObjectURL(new Blob([json], { type: 'application/json' }));
    const link = document.createElement('a');
    link.href = url;
    link.download = exportFilename(data);
    document.body.appendChild(link);
    link.click();
    link.remove();
    URL.revokeObjectURL(url);

    return;
  }

  clearExports();
  const dir = exportDir();
  dir.create({ intermediates: true, idempotent: true });
  const file = new File(dir, exportFilename(data));
  file.write(json);
  await Sharing.shareAsync(file.uri, { dialogTitle: title, mimeType: 'application/json', UTI: 'public.json' });
}
