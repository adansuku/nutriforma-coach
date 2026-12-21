import { countsExercises, decodeDose, describeDose, encodeDose, localNumber, sessionTotals } from './prescription';

const item = (key: string, value: string, label = key) => ({ key, label, value });

describe('describeDose', () => {
  it('puts sets × reps and the weight in the main line, the rest in plain language (B23, B49)', () => {
    const summary = describeDose({
      sets: 4,
      reps: '5-6',
      rest_seconds: 120,
      prescription: [item('weight_kg', '62.5'), item('rir', '2'), item('rpe', '8')],
    });

    expect(summary.main).toBe('4 × 5-6 · 62,5 kg');
    expect(summary.details.map((detail) => detail.text)).toEqual([
      'Descanso 120 s',
      'Deja 2 en reserva',
      'Esfuerzo 8/10',
    ]);
    expect(summary.details[1]).toMatchObject({ label: 'Repeticiones en reserva', value: '2' });
    expect(summary.details[2]).toMatchObject({ label: 'Esfuerzo', value: '8 de 10' });
  });

  it('reads sets without reps as sets of time (B51)', () => {
    const summary = describeDose({
      sets: 2,
      reps: null,
      rest_seconds: 60,
      prescription: [item('sets', '2'), item('duration_minutes', '5'), item('rpe', '4')],
    });

    expect(summary.main).toBe('2 × 5 min');
    expect(summary.details.map((detail) => detail.text)).toEqual(['Descanso 60 s', 'Esfuerzo 4/10']);
  });

  it('reads rounds of time and a lone duration', () => {
    expect(
      describeDose({ sets: null, reps: null, rest_seconds: null, prescription: [item('rounds', '3'), item('work_seconds', '40')] })
        .main,
    ).toBe('3 rondas de 40 s');
    expect(
      describeDose({ sets: null, reps: null, rest_seconds: null, prescription: [item('duration_minutes', '105')] }).main,
    ).toBe('105 min');
  });

  it('uses the singular for one set, rep or round', () => {
    expect(describeDose({ sets: null, reps: '1', rest_seconds: null }).main).toBe('1 repetición');
    expect(describeDose({ sets: 1, reps: null, rest_seconds: null }).main).toBe('1 serie');
  });

  it('falls back to the backend label for an unknown key', () => {
    const summary = describeDose({
      sets: null,
      reps: null,
      rest_seconds: null,
      prescription: [item('cadence', '90', 'Cadencia (rpm)')],
    });

    expect(summary.main).toBeNull();
    expect(summary.details).toEqual([{ key: 'cadence', label: 'Cadencia (rpm)', value: '90', text: 'Cadencia (rpm): 90' }]);
  });

  it('skips blank values', () => {
    expect(describeDose({ sets: null, reps: null, rest_seconds: null, prescription: [item('rpe', ' ')] })).toEqual({
      main: null,
      details: [],
    });
  });
});

describe('sessionTotals', () => {
  it('adds duration and elevation across exercises and sets (B50, B51)', () => {
    expect(
      sessionTotals([
        { sets: 2, reps: null, rest_seconds: null, prescription: [item('duration_minutes', '5')] },
        { sets: null, reps: null, rest_seconds: null, prescription: [item('work_seconds', '90'), item('elevation_gain_m', '400')] },
      ]),
    ).toEqual({ minutes: 12, elevation: 400 });
  });

  it('gives no duration when an exercise has none, so the total is never short', () => {
    expect(
      sessionTotals([
        { sets: 2, reps: null, rest_seconds: null, prescription: [item('duration_minutes', '5')] },
        { sets: 4, reps: '8', rest_seconds: 90 },
      ]).minutes,
    ).toBeNull();
    expect(sessionTotals([])).toEqual({ minutes: null, elevation: null });
  });
});

describe('countsExercises', () => {
  it('is true only when some exercise has reps (B52)', () => {
    expect(countsExercises([{ reps: '8' }, { reps: null }])).toBe(true);
    expect(countsExercises([{ reps: null }, { reps: '  ' }])).toBe(false);
  });
});

describe('encodeDose / decodeDose', () => {
  it('round-trips the prescription through the route param (B33)', () => {
    const dose = { sets: 3, reps: '10', rest_seconds: 60, prescription: [item('weight_kg', '40', 'Peso (kg)')] };

    expect(decodeDose(encodeDose(dose))).toEqual(dose);
  });

  it('returns null for a missing or malformed param and drops bad items', () => {
    expect(decodeDose(undefined)).toBeNull();
    expect(decodeDose('{oops')).toBeNull();
    expect(decodeDose(JSON.stringify({ sets: '3', reps: null, rest_seconds: null }))).toBeNull();
    expect(
      decodeDose(JSON.stringify({ sets: null, reps: null, rest_seconds: null, prescription: [{ key: 1 }, item('rir', '2')] })),
    ).toEqual({ sets: null, reps: null, rest_seconds: null, prescription: [item('rir', '2')] });
  });
});

describe('localNumber', () => {
  it('uses a decimal comma', () => {
    expect(localNumber('1.5')).toBe('1,5');
    expect(localNumber('5-6')).toBe('5-6');
  });
});
