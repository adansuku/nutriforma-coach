import { request } from './client';

/** A closed key with its name already translated by the backend. */
export type LabelledKey = { key: string; name: string };

// Mirrors SportSerializer (NUTRI-049): the configurable sports catalogue.
export type Sport = {
  key: string; // value stored in profile.sport
  name: string;
  icon: string; // Ionicons glyph name; may be one this app build does not ship
  // false → the engine has no rules for this sport (NUTRI-108).
  engine_supported: boolean;
  session_types: LabelledKey[];
  metrics: LabelledKey[];
};

/** Active sports only, most common first: the order to show them in. */
export async function listSports(): Promise<Sport[]> {
  return request<Sport[]>('/sports');
}
