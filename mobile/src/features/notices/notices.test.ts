import type { Notice } from '@/api/notices';
import { noticeRoute, noticeText, relativeDate } from './notices';

const make = (kind: string, payload: Record<string, unknown> = {}): Notice => ({
  id: 'n1',
  kind,
  payload,
  read_at: null,
  created_at: '2026-12-18T10:00:00Z',
});

describe('noticeText', () => {
  it('interpolates the week', () => {
    expect(noticeText(make('plan_generated', { week: 3 })).body).toBe('Hemos preparado tu plan de la semana 3.');
    expect(noticeText(make('checkin_pending', {})).body).not.toContain('{');
  });

  it('shows signed deltas, converting the volume fraction to a percentage', () => {
    const { body } = noticeText(make('checkin_processed', { delta_kcal: -8, delta_volume: -0.25 }));
    expect(body).toBe('Ajustamos tu plan: calorías -8 %, volumen de entreno -25 %.');
  });

  it('handles a single delta and no delta', () => {
    expect(noticeText(make('checkin_processed', { delta_kcal: 5, delta_volume: 0 })).body).toBe(
      'Ajustamos tu plan: calorías +5 %.',
    );
    expect(noticeText(make('checkin_processed', { delta_kcal: null })).body).toContain('sigue como estaba');
  });

  it('shows the coach comment when present', () => {
    expect(noticeText(make('checkin_reviewed', { comment: 'Buen trabajo' })).body).toBe('Te dice: Buen trabajo');
    expect(noticeText(make('checkin_reviewed', { comment: '  ' })).body).toContain('decisión');
  });

  it('falls back to a generic row for unknown kinds', () => {
    expect(noticeText(make('future_kind'))).toEqual({ title: 'Novedad', body: 'Tienes una novedad en tu cuenta.' });
  });
});

describe('noticeRoute', () => {
  it('routes by kind', () => {
    expect(noticeRoute(make('plan_generated'))).toBe('/(app)/plan');
    expect(noticeRoute(make('plan_adjusted_injury'))).toBe('/(app)/plan');
    expect(noticeRoute(make('checkin_pending'))).toBe('/(app)/checkin');
    expect(noticeRoute(make('checkin_reviewed'))).toBe('/(app)/checkin');
    expect(noticeRoute(make('checkin_in_review'))).toBe('/(app)/checkin');
    expect(noticeRoute(make('checkin_processed', { adjustment_id: 'a1' }))).toBe('/(app)/progress');
    expect(noticeRoute(make('checkin_processed', { adjustment_id: null }))).toBe('/(app)/checkin');
    expect(noticeRoute(make('future_kind'))).toBeNull();
  });
});

describe('relativeDate', () => {
  const now = new Date('2026-12-18T12:00:00Z');

  it('speaks in minutes, hours and days', () => {
    expect(relativeDate('2026-12-18T11:59:50Z', now)).toBe('Ahora mismo');
    expect(relativeDate('2026-12-18T11:30:00Z', now)).toBe('Hace 30 min');
    expect(relativeDate('2026-12-18T09:00:00Z', now)).toBe('Hace 3 h');
    expect(relativeDate('2026-12-17T09:00:00Z', now)).toBe('Ayer');
    expect(relativeDate('2026-12-14T12:00:00Z', now)).toBe('Hace 4 días');
  });

  it('falls back to the full date after a month', () => {
    expect(relativeDate('2026-10-05T12:00:00Z', now)).toBe('5 de octubre de 2026');
  });
});

describe('coach notice kinds (NUTRI-059)', () => {
  const base = { id: 'n', payload: {}, read_at: null, created_at: '2026-12-18T10:00:00Z' };

  it('texts plan_assigned, plan_updated and coach_comment', () => {
    expect(noticeText({ ...base, kind: 'plan_assigned' }).title).toBe('Tu entrenador te ha asignado un plan');
    expect(noticeText({ ...base, kind: 'plan_updated' }).title).toBe('Tu entrenador ha actualizado tu plan');
    expect(noticeText({ ...base, kind: 'coach_comment', payload: { comment: 'Bien!' } }).body).toBe('Te dice: Bien!');
    expect(noticeText({ ...base, kind: 'coach_comment' }).body).toBe('Tu entrenador te ha dejado un comentario.');
  });

  it('routes plan notices to the plan and coach comments to Check-in', () => {
    expect(noticeRoute({ ...base, kind: 'plan_assigned' })).toBe('/(app)/plan');
    expect(noticeRoute({ ...base, kind: 'plan_updated' })).toBe('/(app)/plan');
    // The comment is read with the coach's review, in Check-in.
    expect(noticeRoute({ ...base, kind: 'coach_comment' })).toBe('/(app)/checkin');
  });
});

describe('message_new notices (NUTRI-060)', () => {
  it('has its own text and opens the thread', () => {
    expect(noticeText(make('message_new', { conversation_id: 'c1' })).title).toBe('Mensaje de tu entrenador');
    expect(noticeRoute(make('message_new'))).toBe('/(app)/messages');
  });
});
