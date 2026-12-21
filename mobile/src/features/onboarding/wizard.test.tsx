import React from 'react';
import { AccessibilityInfo, Text } from 'react-native';
import * as Reanimated from 'react-native-reanimated';
import { fireEvent, render, screen } from '@testing-library/react-native';
import * as sportsApi from '@/api/sports';
import { sportIcon } from '@/features/onboarding/sport-picker';
import { OnboardingWizard } from '@/features/onboarding/wizard';

jest.mock('@/api/sports');
// Icons draw nothing: once the icon font loads (a selected option's tick,
// NUTRI-113), its glyph would join the text of the alert. The glyph map stays
// real, `sportIcon` reads it.
jest.mock('@expo/vector-icons', () => {
  const actual = jest.requireActual('@expo/vector-icons');
  const Ionicons = Object.assign(() => null, { glyphMap: actual.Ionicons.glyphMap });
  return { ...actual, Ionicons };
});

const mockListSports = sportsApi.listSports as jest.Mock;

const sport = (key: string, name: string, engine_supported = false, icon = 'fitness-outline') => ({
  key,
  name,
  icon,
  engine_supported,
  session_types: [],
  metrics: [],
});

const SPORTS = [
  sport('trail', 'Trail', true, 'trail-sign-outline'),
  sport('boxing', 'Boxeo'),
  sport('padel', 'Pádel', false, 'not-a-real-glyph'),
];

const MANY_SPORTS = [
  ...SPORTS,
  ...Array.from({ length: 6 }, (_, index) => sport(`extra_${index}`, `Extra ${index}`)),
];

function next() {
  fireEvent.press(screen.getByText('Siguiente'));
}

function answer(label: string) {
  fireEvent.press(screen.getByText(label));
  next();
}

// The sports come from the API, so the tile has to be awaited.
async function answerSport(name: string) {
  fireEvent.press(await screen.findByRole('radio', { name }));
  next();
}

// Answers everything before the goal question (step 5).
function reachGoalStep() {
  answer('Hombre');
  fireEvent.changeText(screen.getByLabelText('Edad'), '30');
  next();
  fireEvent.changeText(screen.getByLabelText('Peso (kg)'), '75');
  next();
  fireEvent.changeText(screen.getByLabelText('Altura (cm)'), '175');
  next();
}

// Answers everything before the sport question (step 6).
function reachSportStep() {
  reachGoalStep();
  answer('Perder grasa');
}

async function finishFromLevel() {
  answer('Principiante');
  fireEvent.changeText(screen.getByLabelText('Días por semana'), '4');
  next();
  fireEvent.changeText(screen.getByLabelText('Minutos por sesión'), '45');
  next();
  answer('Casa');
  next();
  next();
  fireEvent.press(screen.getByText('Crear mi plan'));
}

describe('OnboardingWizard', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockListSports.mockResolvedValue(SPORTS);
  });

  it('asks one question per screen and blocks "Siguiente" until answered', () => {
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);

    expect(screen.getByText('¿Cómo te defines?')).toBeOnTheScreen();
    expect(screen.getByText('Paso 1 de 13')).toBeOnTheScreen();

    // A disabled «Siguiente» keeps the user on the same question.
    next();
    expect(screen.getByText('¿Cómo te defines?')).toBeOnTheScreen();

    answer('Hombre');
    expect(screen.getByText('¿Cuántos años tienes?')).toBeOnTheScreen();
  });

  it('keeps the answers when going back', () => {
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);

    answer('Mujer');
    fireEvent.changeText(screen.getByLabelText('Edad'), '34');
    next();

    expect(screen.getByText('¿Cuánto pesas?')).toBeOnTheScreen();
    fireEvent.press(screen.getByText('Atrás'));
    expect(screen.getByLabelText('Edad')).toHaveDisplayValue('34');
  });

  it('rejects out-of-range numbers', () => {
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);
    answer('Hombre');

    fireEvent.changeText(screen.getByLabelText('Edad'), '5');
    next();
    expect(screen.getByText('¿Cuántos años tienes?')).toBeOnTheScreen();
  });

  it('explains why it asks for sex', () => {
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);

    expect(screen.getByText('Lo usamos para calcular las calorías que necesitas.')).toBeOnTheScreen();
  });

  it('titles each step with its question as a header (A26)', () => {
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);

    expect(screen.getByRole('header')).toBeOnTheScreen();
  });

  describe('step change (A24, NUTRI-113)', () => {
    afterEach(() => jest.restoreAllMocks());

    it('slides the new step in and moves the screen reader to its question', () => {
      const send = jest.spyOn(AccessibilityInfo, 'sendAccessibilityEvent').mockImplementation(() => {});
      send.mockClear();
      render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);

      expect(screen.getByTestId('onboarding-step').props.entering).toBeDefined();
      expect(send).not.toHaveBeenCalled();
      answer('Hombre');

      const question = screen.getByRole('header', { name: '¿Cuántos años tienes?' });
      expect(send).toHaveBeenCalledTimes(1);
      expect(send.mock.calls[0][1]).toBe('focus');
      expect(question).toBeOnTheScreen();
    });

    it('changes step without motion under Reduce Motion', () => {
      jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
      render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);

      answer('Hombre');
      expect(screen.getByRole('header', { name: '¿Cuántos años tienes?' })).toBeOnTheScreen();
      expect(screen.getByTestId('onboarding-step').props.entering).toBeUndefined();
    });
  });

  it('announces a submit error right above the button (A23)', () => {
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} error="No pudimos guardar tu perfil." />);

    expect(screen.getByRole('alert')).toHaveTextContent('No pudimos guardar tu perfil.');
  });

  it('keeps the header action on every step', () => {
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} headerAction={<Text>Salir</Text>} />);

    expect(screen.getByText('Salir')).toBeOnTheScreen();
    answer('Hombre');
    expect(screen.getByText('Salir')).toBeOnTheScreen();
  });

  it('keeps the header action down to the last step', () => {
    render(
      <OnboardingWizard
        submitLabel="Crear mi plan"
        onSubmit={jest.fn()}
        headerAction={<Text>Salir</Text>}
        initial={{
          sex: 'female', age: '34', weight: '62', height: '168', goal: 'health', sport: 'road',
          level: 'advanced', days_per_week: '3', session_minutes: '60', equipment: 'gym',
        }}
      />,
    );

    while (!screen.queryByText('Crear mi plan')) {
      expect(screen.getByText('Salir')).toBeOnTheScreen();
      next();
    }
    expect(screen.getByText('Salir')).toBeOnTheScreen();
  });

  // Each row: the numeric step to stop on, a wrong value, its message, a good value.
  it.each([
    ['Edad', '999', 'Escribe tu edad como número entero entre 14 y 100.', '30'],
    ['Edad', '30,5', 'Escribe tu edad como número entero entre 14 y 100.', '30'],
    ['Peso (kg)', '20', 'Escribe un peso entre 30 y 300 kg.', '75,5'],
    ['Altura (cm)', '1,75', 'Escribe una altura entre 120 y 230 cm.', '175'],
    ['Días por semana', '8', 'Escribe un número entero de días entre 1 y 7.', '4'],
    ['Minutos por sesión', '5', 'Escribe un número entero de minutos entre 10 y 180.', '45'],
    ['% de grasa', '80', 'Escribe un porcentaje entre 3 y 60, o déjalo en blanco.', ''],
  ])('says what %s accepts when given %s', (label, wrong, message, good) => {
    render(
      <OnboardingWizard
        submitLabel="Crear mi plan"
        onSubmit={jest.fn()}
        initial={{
          sex: 'female', age: '34', weight: '62', height: '168', goal: 'health', sport: 'road',
          level: 'advanced', days_per_week: '3', session_minutes: '60', equipment: 'gym',
        }}
      />,
    );
    while (!screen.queryByLabelText(label)) next();

    expect(screen.queryByRole('alert')).toBeNull();
    fireEvent.changeText(screen.getByLabelText(label), wrong);
    expect(screen.getByRole('alert')).toHaveTextContent(message);
    next();
    expect(screen.getByLabelText(label)).toBeOnTheScreen();

    fireEvent.changeText(screen.getByLabelText(label), good);
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('accepts a comma decimal in the numeric fields', async () => {
    const onSubmit = jest.fn();
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} />);

    answer('Hombre');
    fireEvent.changeText(screen.getByLabelText('Edad'), '30');
    next();
    fireEvent.changeText(screen.getByLabelText('Peso (kg)'), '75,5');
    next();
    fireEvent.changeText(screen.getByLabelText('Altura (cm)'), '175');
    next();
    answer('Perder grasa');
    await answerSport('Trail');
    answer('Principiante');
    fireEvent.changeText(screen.getByLabelText('Días por semana'), '4');
    next();
    fireEvent.changeText(screen.getByLabelText('Minutos por sesión'), '45');
    next();
    answer('Casa');
    next();
    next();
    fireEvent.press(screen.getByText('Crear mi plan'));

    expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ weight: 75.5 }));
  });

  it('works prefilled for editing a profile', () => {
    render(
      <OnboardingWizard
        submitLabel="Guardar cambios"
        onSubmit={jest.fn()}
        initial={{ sex: 'female', age: '34', weight: '62', height: '168' }}
      />,
    );

    expect(screen.getByText('Paso 1 de 13')).toBeOnTheScreen();
    next();
    expect(screen.getByLabelText('Edad')).toHaveDisplayValue('34');
  });

  it('submits the profile after the optional questions', async () => {
    const onSubmit = jest.fn();
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} />);

    answer('Hombre');
    fireEvent.changeText(screen.getByLabelText('Edad'), '30');
    next();
    fireEvent.changeText(screen.getByLabelText('Peso (kg)'), '75');
    next();
    fireEvent.changeText(screen.getByLabelText('Altura (cm)'), '175');
    next();
    answer('Perder grasa');
    await answerSport('Trail');
    answer('Principiante');
    fireEvent.changeText(screen.getByLabelText('Días por semana'), '4');
    next();
    fireEvent.changeText(screen.getByLabelText('Minutos por sesión'), '45');
    next();
    answer('Casa');

    // Optional steps can be skipped with «Siguiente».
    next();
    next();
    fireEvent.press(screen.getByText('Crear mi plan'));

    expect(onSubmit).toHaveBeenCalledWith({
      age: 30,
      sex: 'male',
      weight: 75,
      height: 175,
      goal: 'lose_fat',
      sport: 'trail',
      level: 'beginner',
      days_per_week: 4,
      session_minutes: 45,
      equipment: 'home',
      // Always sent so editing the profile can clear them (NUTRI-067).
      diet_prefs: [],
      allergies: [],
    });
  });

  // Fills every required step and stops on the diet step (step 12).
  async function reachDietStep() {
    answer('Hombre');
    fireEvent.changeText(screen.getByLabelText('Edad'), '30');
    next();
    fireEvent.changeText(screen.getByLabelText('Peso (kg)'), '75');
    next();
    fireEvent.changeText(screen.getByLabelText('Altura (cm)'), '175');
    next();
    answer('Perder grasa');
    await answerSport('Trail');
    answer('Principiante');
    fireEvent.changeText(screen.getByLabelText('Días por semana'), '4');
    next();
    fireEvent.changeText(screen.getByLabelText('Minutos por sesión'), '45');
    next();
    answer('Casa');
    next();
  }

  it('sends the chosen diet and allergies as arrays of closed values', async () => {
    const onSubmit = jest.fn();
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} />);
    await reachDietStep();

    expect(screen.getByText('¿Sigues alguna dieta?')).toBeOnTheScreen();
    fireEvent.press(screen.getByRole('checkbox', { name: 'Vegana' }));
    next();

    expect(screen.getByText('¿Tienes alguna alergia?')).toBeOnTheScreen();
    fireEvent.press(screen.getByRole('checkbox', { name: 'Gluten' }));
    fireEvent.press(screen.getByRole('checkbox', { name: 'Frutos secos' }));
    expect(screen.getByRole('checkbox', { name: 'Pescado y marisco' })).not.toBeChecked();
    fireEvent.press(screen.getByText('Crear mi plan'));

    expect(onSubmit).toHaveBeenCalledWith(
      expect.objectContaining({ diet_prefs: ['vegan'], allergies: ['frutos_secos', 'gluten'] }),
    );
  });

  it('sends the typed food aversions, trimmed', async () => {
    const onSubmit = jest.fn();
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} />);
    await reachDietStep();
    next();

    const input = screen.getByLabelText('Alimentos que no te gustan');
    expect(input.props.placeholder).toBe('No me gusta la coliflor, el pepino…');
    expect(input.props.maxLength).toBe(1000);
    fireEvent.changeText(input, '  No me gusta la coliflor ');
    fireEvent.press(screen.getByText('Crear mi plan'));

    expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ food_aversions: 'No me gusta la coliflor' }));
  });

  it.each([
    ['sends the typed secondary goal, trimmed', '  Correr un 10K ', 'Correr un 10K'],
    ['omits the secondary goal when left blank', '   ', undefined],
  ])('%s', async (_name, typed, sent) => {
    const onSubmit = jest.fn();
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} />);
    reachGoalStep();

    const input = screen.getByLabelText('Objetivo secundario (opcional)');
    expect(input.props.maxLength).toBe(120);
    fireEvent.changeText(input, typed);
    answer('Perder grasa');
    await answerSport('Trail');
    await finishFromLevel();

    expect(onSubmit).toHaveBeenCalledTimes(1);
    const payload = onSubmit.mock.calls[0][0];
    expect(payload.secondary_goal).toBe(sent);
    expect('secondary_goal' in payload).toBe(sent !== undefined);
  });

  it('omits the food aversions when left blank', async () => {
    const onSubmit = jest.fn();
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} />);
    await reachDietStep();
    next();

    fireEvent.changeText(screen.getByLabelText('Alimentos que no te gustan'), '   ');
    fireEvent.press(screen.getByText('Crear mi plan'));

    expect(onSubmit).toHaveBeenCalledTimes(1);
    expect(onSubmit.mock.calls[0][0]).not.toHaveProperty('food_aversions');
  });

  it('removes a value when its chip is pressed again', async () => {
    const onSubmit = jest.fn();
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} />);
    await reachDietStep();

    fireEvent.press(screen.getByRole('checkbox', { name: 'Vegetariana' }));
    fireEvent.press(screen.getByRole('checkbox', { name: 'Sin lactosa' }));
    fireEvent.press(screen.getByRole('checkbox', { name: 'Vegetariana' }));
    expect(screen.getByRole('checkbox', { name: 'Vegetariana' })).not.toBeChecked();
    next();
    fireEvent.press(screen.getByText('Crear mi plan'));

    expect(onSubmit).toHaveBeenCalledWith(
      expect.objectContaining({ diet_prefs: ['lactose_free'], allergies: [] }),
    );
  });

  it('shows the prefilled diet and allergies as checked and can clear them', () => {
    const onSubmit = jest.fn();
    render(
      <OnboardingWizard
        submitLabel="Guardar cambios"
        onSubmit={onSubmit}
        initial={{
          sex: 'female', age: '34', weight: '62', height: '168', goal: 'health', sport: 'road',
          level: 'advanced', days_per_week: '3', session_minutes: '60', equipment: 'gym',
          diet_prefs: ['vegetarian'], allergies: ['marisco', 'huevo'],
        }}
      />,
    );
    for (let i = 0; i < 11; i += 1) next();

    expect(screen.getByRole('checkbox', { name: 'Vegetariana' })).toBeChecked();
    expect(screen.getByRole('checkbox', { name: 'Vegana' })).not.toBeChecked();
    next();

    expect(screen.getByRole('checkbox', { name: 'Pescado y marisco' })).toBeChecked();
    expect(screen.getByRole('checkbox', { name: 'Huevo' })).toBeChecked();
    fireEvent.press(screen.getByRole('checkbox', { name: 'Pescado y marisco' }));
    fireEvent.press(screen.getByRole('checkbox', { name: 'Huevo' }));
    fireEvent.press(screen.getByText('Guardar cambios'));

    expect(onSubmit).toHaveBeenCalledWith(
      expect.objectContaining({ diet_prefs: ['vegetarian'], allergies: [] }),
    );
  });

  describe('sport question (NUTRI-108)', () => {
    it('falls back to a generic icon for a glyph this build does not ship', () => {
      expect(sportIcon('trail-sign-outline')).toBe('trail-sign-outline');
      expect(sportIcon('barbell-outline')).toBe('barbell-outline');
      expect(sportIcon('flash-outline')).toBe('flash-outline');
      expect(sportIcon('not-a-real-glyph')).toBe('fitness-outline');
    });

    it.each([
      ['Boxeo', 'boxing'],
      ['Pádel', 'padel'],
    ])('chooses %s and submits it', async (name, key) => {
      const onSubmit = jest.fn();
      render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} />);
      reachSportStep();

      await answerSport(name);
      await finishFromLevel();

      expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ sport: key }));
    });

    it('shows any sport the API adds, in its order, with one selected', async () => {
      mockListSports.mockResolvedValue([sport('curling', 'Curling'), ...SPORTS]);
      render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);
      reachSportStep();

      fireEvent.press(await screen.findByRole('radio', { name: 'Curling' }));

      expect(screen.getAllByRole('radio').map((tile) => tile.props.accessibilityLabel)).toEqual([
        'Curling', 'Trail', 'Boxeo', 'Pádel',
      ]);
      expect(screen.getByRole('radio', { name: 'Curling' })).toBeSelected();
      expect(screen.getByRole('radio', { name: 'Trail' })).not.toBeSelected();
      expect(screen.queryByLabelText('Buscar deporte')).toBeNull();
    });

    it('has no search box with exactly 8 sports', async () => {
      mockListSports.mockResolvedValue(MANY_SPORTS.slice(0, 8));
      render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);
      reachSportStep();

      expect(await screen.findAllByRole('radio')).toHaveLength(8);
      expect(screen.queryByLabelText('Buscar deporte')).toBeNull();
    });

    it('preselects the stored sport when editing and submits the new choice', async () => {
      const onSubmit = jest.fn();
      render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} initial={{ sport: 'trail' }} />);
      reachSportStep();

      expect(await screen.findByRole('radio', { name: 'Trail' })).toBeSelected();
      expect(screen.queryByRole('radio', { name: 'Tu deporte actual' })).toBeNull();
      await answerSport('Pádel');
      await finishFromLevel();

      expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ sport: 'padel' }));
    });

    it('searches ignoring accents and case when there are more than 8 sports', async () => {
      mockListSports.mockResolvedValue(MANY_SPORTS);
      render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);
      reachSportStep();

      fireEvent.changeText(await screen.findByLabelText('Buscar deporte'), 'PADEL');
      expect(screen.getByRole('radio', { name: 'Pádel' })).toBeOnTheScreen();
      expect(screen.queryByRole('radio', { name: 'Boxeo' })).toBeNull();

      fireEvent.changeText(screen.getByLabelText('Buscar deporte'), 'zzz');
      expect(screen.queryByRole('radio')).toBeNull();
      expect(screen.getByText('No encontramos ningún deporte con ese nombre.')).toBeOnTheScreen();
    });

    it('shows loading, then an error that can be retried', async () => {
      mockListSports.mockRejectedValueOnce(new Error('network'));
      render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);
      reachSportStep();

      expect(await screen.findByText('No pudimos cargar los deportes.')).toBeOnTheScreen();
      fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));
      expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();

      expect(await screen.findByRole('radio', { name: 'Boxeo' })).toBeOnTheScreen();
      expect(mockListSports).toHaveBeenCalledTimes(2);
    });

    it('keeps a stored sport that is no longer listed as the current one', async () => {
      const onSubmit = jest.fn();
      render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} initial={{ sport: 'skating' }} />);
      reachSportStep();

      const current = await screen.findByRole('radio', { name: 'Tu deporte actual' });
      expect(current).toBeSelected();

      // Picking another one can be undone.
      fireEvent.press(screen.getByRole('radio', { name: 'Boxeo' }));
      fireEvent.press(screen.getByRole('radio', { name: 'Tu deporte actual' }));
      next();
      await finishFromLevel();

      expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ sport: 'skating' }));
    });

    it('explains the general plan only for sports the engine does not know', async () => {
      render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={jest.fn()} />);
      reachSportStep();
      const hint = /Sin entrenador tendrás un plan general de fuerza/;

      fireEvent.press(await screen.findByRole('radio', { name: 'Trail' }));
      expect(screen.queryByText(hint)).toBeNull();

      fireEvent.press(screen.getByRole('radio', { name: 'Boxeo' }));
      expect(screen.getByText(hint)).toBeOnTheScreen();
    });
  });
});
