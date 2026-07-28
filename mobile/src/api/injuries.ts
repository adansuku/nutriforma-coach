import { request } from './client';

export type Injury = {
  id: string;
  profile_id: string;
  area: string;
  note: string | null;
};

export type InjuryInput = {
  area: string;
  note?: string;
};

export async function listInjuries(): Promise<Injury[]> {
  return request<Injury[]>('/profiles/injuries');
}

export async function createInjury(input: InjuryInput): Promise<Injury> {
  return request<Injury>('/profiles/injuries', { method: 'POST', body: { injury: input } });
}

export async function deleteInjury(id: string): Promise<void> {
  return request<void>(`/profiles/injuries/${id}`, { method: 'DELETE' });
}
