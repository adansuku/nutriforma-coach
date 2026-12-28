import { request } from './client';

export type Checkin = {
  id: string;
  week: number;
  date: string | null;
  weight: number | null;
  energy: number | null;
  hunger: number | null;
  sleep: number | null;
  adherence: number | null;
  workouts_done: number | null;
  digest_bloating: number | null;
  digest_transit: number | null;
  rpe: number | null;
  performance: number | null;
  discomfort: string | null;
  // Only on GET /checkins items. Null for solo athletes.
  review?: CheckinReview | null;
};

export type ReviewStatus = 'proposed' | 'applied' | 'modified' | 'discarded' | 'superseded';

// The coach's review of a coached athlete's check-in (NUTRI-061). Everything but
// status is null while proposed or superseded: the athlete never sees the
// proposal. Units match Adjustment.
export type CheckinReview = {
  status: ReviewStatus;
  comment: string | null;
  delta_kcal: number | null;
  delta_volume: number | null;
  notes: string | null;
  decided_at: string | null;
};

// What the backend already knows before the user fills the form.
// workouts_done counts the distinct days with a completed session in the
// latest training plan (NUTRI-024); older backends send null. The form uses it
// as the initial answer and the user can still correct it.
export type CheckinPrepare = {
  week: number;
  weight: number | null;
  workouts_done: number | null;
  workouts_planned: number;
};

// The single governing rule's outcome, or null if none applied.
// delta_kcal is already a percentage (e.g. -8 means -8%), despite the name.
// delta_volume is a fraction (e.g. -0.25 means -25%).
export type Adjustment = {
  id: string;
  checkin_id: string;
  date: string | null;
  delta_kcal: number | null;
  delta_volume: number | null;
  notes: string | null;
  rule: string | null;
};

// Fields accepted by POST /checkins (checkin_params on the backend).
export type CheckinInput = {
  week: number;
  date?: string;
  weight?: number;
  energy?: number;
  hunger?: number;
  sleep?: number;
  adherence?: number;
  workouts_done?: number;
  digest_bloating?: number;
  digest_transit?: number;
  rpe?: number;
  performance?: number;
  discomfort?: string;
};

// adjustment is null while the coach has not decided.
export type CheckinResult = {
  checkin: Checkin;
  adjustment: Adjustment | null;
  review?: CheckinReview | null;
};

export async function prepareCheckin(): Promise<CheckinPrepare> {
  return request<CheckinPrepare>('/checkins/prepare');
}

export async function createCheckin(
  input: CheckinInput,
): Promise<CheckinResult> {
  return request<CheckinResult>('/checkins', {
    method: 'POST',
    body: { checkin: input },
  });
}

export async function listCheckins(): Promise<Checkin[]> {
  return request<Checkin[]>('/checkins');
}

export async function listAdjustments(): Promise<Adjustment[]> {
  return request<Adjustment[]>('/adjustments');
}
