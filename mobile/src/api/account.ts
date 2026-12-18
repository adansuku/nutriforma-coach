import { request } from './client';

// Everything the backend holds about the signed-in user (GDPR access and
// portability, NUTRI-034). Left untyped on purpose: it is saved as is.
export type AccountExport = Record<string, unknown> & { exported_at?: string };

export async function exportAccountData(): Promise<AccountExport> {
  return request<AccountExport>('/users/me/export');
}

// Irreversible: hard-deletes the account. The password is re-asked server-side;
// a wrong one, or being the last owner of an organization, fails with a 422.
export async function deleteAccount(password: string): Promise<void> {
  await request<void>('/users/me', { method: 'DELETE', body: { password } });
}
