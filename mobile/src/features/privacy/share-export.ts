import { Platform, Share } from 'react-native';
import type { AccountExport } from '@/api/account';

export function exportFilename(data: AccountExport, now: Date = new Date()): string {
  const stamp = (data.exported_at ?? now.toISOString()).slice(0, 10);

  return `nutriforma-${stamp}.json`;
}

// Hands the JSON to the user: a file download on web, the share sheet on
// native (no extra native module needed).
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

  await Share.share({ title, message: json });
}
