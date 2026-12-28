import * as plansApi from '@/api/plans';
import type { Message } from '@/api/messages';
import { anchorHref, anchorLabel, cursorOf, dayHeading, mergeMessages } from './messages';

jest.mock('@/api/plans');
const plans = plansApi as jest.Mocked<typeof plansApi>;

const msg = (id: string, created_at: string): Message => ({
  id,
  conversation_id: 'c1',
  from: 'coach',
  mine: false,
  sender: { id: 'u1', name: 'Ana' },
  body: id,
  image_url: null,
  session_id: null,
  meal_id: null,
  anchor: null,
  created_at,
});

describe('mergeMessages', () => {
  it('appends new messages, ignores duplicates and keeps order', () => {
    const a = msg('a', '2026-12-18T10:00:00.000001Z');
    const b = msg('b', '2026-12-18T10:01:00.000001Z');
    const merged = mergeMessages([b], [a, b]);
    expect(merged.map((m) => m.id)).toEqual(['a', 'b']);
    expect(mergeMessages(merged, [a])).toBe(merged);
  });

  it('exposes the newest created_at as cursor', () => {
    expect(cursorOf([])).toBeUndefined();
    expect(cursorOf([msg('a', '2026-12-18T10:00:00.000001Z'), msg('b', '2026-12-18T10:01:00.000002Z')])).toBe(
      '2026-12-18T10:01:00.000002Z',
    );
  });
});

describe('labels', () => {
  it('labels an anchor with its kind, title and date', () => {
    expect(anchorLabel({ type: 'session', id: 's1', date: '2026-12-21', title: 'Fuerza' })).toBe(
      'Sobre tu entreno · Fuerza · 21 de diciembre',
    );
    expect(anchorLabel({ type: 'meal', id: 'm1', date: null, title: 'Pollo' })).toBe('Sobre tu comida · Pollo');
  });

  it('headings say today and yesterday', () => {
    const now = new Date(2026, 11, 18, 12, 0);
    expect(dayHeading(new Date(2026, 11, 18, 8, 0).toISOString(), now)).toBe('Hoy');
    expect(dayHeading(new Date(2026, 11, 17, 8, 0).toISOString(), now)).toBe('Ayer');
    expect(dayHeading(new Date(2026, 11, 1, 8, 0).toISOString(), now)).toBe('1 de diciembre de 2026');
  });
});

describe('anchorHref', () => {
  beforeEach(() => jest.resetAllMocks());

  it('opens the training session in the latest plan', async () => {
    plans.latestTrainingPlan.mockResolvedValue({ id: 't1', sessions: [{ id: 's1' }] } as never);
    expect(await anchorHref({ type: 'session', id: 's1', date: null, title: 'x' })).toEqual({
      pathname: '/(app)/training/[id]',
      params: { id: 't1', sessionId: 's1' },
    });
  });

  it('opens the nutrition plan on the meal day', async () => {
    plans.latestNutritionPlan.mockResolvedValue({ id: 'n1', meals: [{ id: 'm1', day: 4 }] } as never);
    expect(await anchorHref({ type: 'meal', id: 'm1', date: null, title: 'x' })).toEqual({
      pathname: '/(app)/nutrition/[id]',
      params: { id: 'n1', day: '4' },
    });
  });

  it('returns null when the target is gone or the lookup fails', async () => {
    plans.latestTrainingPlan.mockResolvedValue({ id: 't1', sessions: [] } as never);
    expect(await anchorHref({ type: 'session', id: 's9', date: null, title: 'x' })).toBeNull();
    plans.latestNutritionPlan.mockRejectedValue(new Error('boom'));
    expect(await anchorHref({ type: 'meal', id: 'm1', date: null, title: 'x' })).toBeNull();
  });
});
