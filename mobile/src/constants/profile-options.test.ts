import { EQUIPMENT, GOAL, INJURY_AREAS, LEVEL, SEX, type Option } from '@/constants/profile-options';
import { EXERCISE_REASONS, MEAL_REASONS } from '@/features/plan/substitution-reasons';

const pairs = (options: Option[]) => options.map(({ value, label }) => [value, label]);

describe('closed option labels from the dictionary', () => {
  it('keeps the profile values and their Spanish labels', () => {
    expect(pairs(SEX)).toEqual([['male', 'Hombre'], ['female', 'Mujer']]);
    expect(pairs(GOAL)).toEqual([
      ['lose_fat', 'Perder grasa'],
      ['strength', 'Fuerza'],
      ['performance', 'Rendimiento'],
      ['health', 'Salud'],
      ['rehab', 'Readaptación'],
    ]);
    expect(pairs(LEVEL)).toEqual([
      ['beginner', 'Principiante'],
      ['intermediate', 'Intermedio'],
      ['advanced', 'Avanzado'],
    ]);
    expect(pairs(EQUIPMENT)).toEqual([['home', 'Casa'], ['gym', 'Gimnasio']]);
    expect(INJURY_AREAS.map((o) => o.label)).toEqual([
      'Rodilla', 'Tobillo', 'Cadera', 'Isquiotibial', 'Hombro', 'Muñeca', 'Codo', 'Lumbar', 'Espalda', 'Cuello',
    ]);
  });

  it('resolves every substitution reason', () => {
    expect(EXERCISE_REASONS.map((o) => o.label)).toEqual([
      'No me gusta', 'No tengo material', 'Molestia o lesión', 'Falta de tiempo', 'Otro',
    ]);
    expect(MEAL_REASONS.map((o) => o.label)).toEqual([
      'No me gusta', 'Sin ingredientes', 'Falta de tiempo', 'Otro',
    ]);
  });
});
