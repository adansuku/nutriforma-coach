import { request } from './client';

export type Measurement = {
  id: string;
  date: string | null;
  weight: number | null;
  body_fat_pct: number | null;
  measurements: Record<string, number> | null; // free-form body-part measurements (waist, hip, etc.)
  photo_url: string | null;
};

// Fields accepted by POST /measurements (measurement_params on the backend).
export type MeasurementInput = {
  date?: string;
  weight?: number;
  body_fat_pct?: number;
  measurements?: Record<string, number>;
  photo_url?: string;
};

export type ProgressPoint = { date: string; value: number };

// Mirrors the real GET /progress response — only these 4 series exist today
// (the API contract doc also lists microbiota series that ProgressQuery
// doesn't implement yet).
export type ProgressSeries = {
  weight: ProgressPoint[];
  adherence: ProgressPoint[];
  performance: ProgressPoint[];
  energy: ProgressPoint[];
};

export async function listMeasurements(): Promise<Measurement[]> {
  return request<Measurement[]>('/measurements');
}

export async function createMeasurement(input: MeasurementInput): Promise<Measurement> {
  return request<Measurement>('/measurements', { method: 'POST', body: { measurement: input } });
}

export async function getProgress(params?: { from?: string; to?: string }): Promise<ProgressSeries> {
  const qs = params ? new URLSearchParams(params as Record<string, string>).toString() : '';
  return request<ProgressSeries>(`/progress${qs ? `?${qs}` : ''}`);
}
