import React from 'react';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import EditProfile from '@/app/(app)/edit-profile';
import * as profileApi from '@/api/profile';
import * as sportsApi from '@/api/sports';
import { ApiError } from '@/api/client';

const mockBack = jest.fn();
const mockReplace = jest.fn();
let mockCanGoBack = true;
const mockRefreshProfile = jest.fn();
let mockUser: Record<string, unknown> | null = null;

// Focus runs the effect on mount; `focusAgain` replays it as expo-router does
// when the user comes back to the already-mounted screen.
let mockFocusCallback: (() => void) | null = null;
const focusAgain = () => act(async () => { mockFocusCallback?.(); });
jest.mock('expo-router', () => ({
  useRouter: () => ({ back: mockBack, replace: mockReplace, canGoBack: () => mockCanGoBack }),
  useFocusEffect: (callback: () => void) => {
    mockFocusCallback = callback;
    jest.requireActual('react').useEffect(callback, [callback]);
  },
}));
jest.mock('@/auth/context', () => ({
  useAuth: () => ({ user: mockUser, refreshProfile: mockRefreshProfile }),
}));
jest.mock('@/api/profile');
jest.mock('@/api/sports');

const mockGetProfile = profileApi.getProfile as jest.Mock;
const mockUpdateProfile = profileApi.updateProfile as jest.Mock;
const mockListSports = sportsApi.listSports as jest.Mock;

const sport = (key: string, name: string, engine_supported = false) => ({
  key, name, icon: 'fitness-outline', engine_supported, session_types: [], metrics: [],
});

const profile = {
  id: 'p1',
  user_id: 'u1',
  age: 34,
  sex: 'female',
  weight: 62,
  height: 168,
  body_fat_pct: 22,
  goal: 'health',
  sport: 'road',
  level: 'advanced',
  days_per_week: 3,
  session_minutes: 60,
  equipment: 'gym',
  // `pescetarian` and `kiwi` are not closed values: they cannot show as chips.
  diet_prefs: ['vegan', 'pescetarian'],
  allergies: ['kiwi', 'gluten'],
  food_aversions: 'Coliflor',
  secondary_goal: 'Correr un 10K',
};

const PLAN_NOTICE = 'Si ya tienes un plan, al guardar se vuelve a preparar tu semana en curso con estos datos.';
const GENERIC_ERROR = 'No pudimos guardar los cambios. Inténtalo de nuevo.';

const button = (name: string) => screen.getByRole('button', { name });
const queryButton = (name: string) => screen.queryByRole('button', { name });
const chip = (name: string) => screen.getByRole('checkbox', { name });
const type = (label: string, value: string) => fireEvent.changeText(screen.getByLabelText(label), value);
const press = async (name: string) => {
  await act(async () => { fireEvent.press(button(name)); });
};

async function open() {
  render(<EditProfile />);
  await screen.findByLabelText('Edad');
  // Let the sports catalogue settle too.
  await screen.findByText('Asfalto');
}

describe('Edit profile screen (NUTRI-106)', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCanGoBack = true;
    mockUser = { id: 'u1' };
    mockGetProfile.mockResolvedValue(profile);
    mockUpdateProfile.mockResolvedValue(profile);
    mockRefreshProfile.mockResolvedValue(undefined);
    mockListSports.mockResolvedValue([sport('road', 'Asfalto', true), sport('boxing', 'Boxeo')]);
  });

  it('shows every section with the stored values and nothing to save', async () => {
    await open();

    for (const heading of ['Editar perfil', 'Datos personales', 'Objetivo', 'Entrenamiento', 'Dieta y alergias']) {
      expect(screen.getByRole('header', { name: heading })).toBeOnTheScreen();
    }
    expect(screen.getByLabelText('Edad')).toHaveDisplayValue('34');
    expect(screen.getByLabelText('% de grasa')).toHaveDisplayValue('22');
    expect(screen.getByRole('radio', { name: 'Mujer' })).toBeSelected();
    expect(screen.getByRole('radio', { name: 'Gimnasio' })).toBeSelected();
    expect(chip('Vegana')).toBeChecked();
    expect(chip('Gluten')).toBeChecked();
    expect(screen.queryByText('Guardar')).toBeNull();
    expect(screen.queryByText(PLAN_NOTICE)).toBeNull();
  });

  it('shows the stored aversions and sends the edited text only', async () => {
    mockUpdateProfile.mockResolvedValue({ ...profile, food_aversions: 'Coliflor y pepino' });
    await open();

    const input = screen.getByLabelText('Alimentos que no te gustan');
    expect(input.props.value).toBe('Coliflor');
    expect(input.props.maxLength).toBe(1000);
    fireEvent.changeText(input, 'Coliflor y pepino');
    // Aversions alone do not regenerate the week, so the notice would be false.
    expect(screen.queryByText(PLAN_NOTICE)).toBeNull();
    await press('Guardar Dieta y alergias');

    expect(mockUpdateProfile).toHaveBeenCalledWith({ food_aversions: 'Coliflor y pepino' });
  });

  it('clears the aversions by sending null when emptied', async () => {
    mockUpdateProfile.mockResolvedValue({ ...profile, food_aversions: null });
    await open();

    fireEvent.changeText(screen.getByLabelText('Alimentos que no te gustan'), '  ');
    await press('Guardar Dieta y alergias');

    expect(mockUpdateProfile).toHaveBeenCalledWith({ food_aversions: null });
  });

  it('shows the stored secondary goal and sends the edited text only, without the plan notice', async () => {
    mockUpdateProfile.mockResolvedValue({ ...profile, secondary_goal: 'Mejorar movilidad' });
    await open();

    const input = screen.getByLabelText('Objetivo secundario (opcional)');
    expect(input.props.value).toBe('Correr un 10K');
    expect(input.props.maxLength).toBe(120);
    fireEvent.changeText(input, 'Mejorar movilidad');
    // It alone does not regenerate the week, so the notice would be false.
    expect(screen.queryByText(PLAN_NOTICE)).toBeNull();
    await press('Guardar Objetivo');

    expect(mockUpdateProfile).toHaveBeenCalledWith({ secondary_goal: 'Mejorar movilidad' });
  });

  it('clears the secondary goal by sending null when emptied', async () => {
    mockUpdateProfile.mockResolvedValue({ ...profile, secondary_goal: null });
    await open();

    fireEvent.changeText(screen.getByLabelText('Objetivo secundario (opcional)'), ' ');
    await press('Guardar Objetivo');

    expect(mockUpdateProfile).toHaveBeenCalledWith({ secondary_goal: null });
  });

  it('adds an allergy with a chip and Guardar, sending only that field', async () => {
    mockUpdateProfile.mockResolvedValue({ ...profile, allergies: ['huevo', 'gluten'] });
    await open();

    fireEvent.press(chip('Huevo'));
    expect(screen.getByText(PLAN_NOTICE)).toBeOnTheScreen();
    await press('Guardar Dieta y alergias');

    expect(mockUpdateProfile).toHaveBeenCalledWith({ allergies: ['huevo', 'gluten'] });
    expect(mockRefreshProfile).toHaveBeenCalled();
    expect(screen.getByText('Guardado')).toBeOnTheScreen();
    expect(chip('Huevo')).toBeChecked();
    expect(queryButton('Guardar Dieta y alergias')).toBeNull();
    expect(mockBack).not.toHaveBeenCalled();
  });

  it('compares parsed values, not the typed text', async () => {
    await open();

    type('Peso (kg)', '62,0');

    expect(queryButton('Guardar Datos personales')).toBeNull();
  });

  it('sends the changed numbers parsed, and null for an emptied body fat', async () => {
    await open();

    type('Peso (kg)', '63,5');
    type('% de grasa', '');
    await press('Guardar Datos personales');

    expect(mockUpdateProfile).toHaveBeenCalledWith({ weight: 63.5, body_fat_pct: null });
  });

  it('shows the accepted values and blocks saving an invalid field', async () => {
    await open();

    type('Edad', '999');

    expect(screen.getByRole('alert')).toHaveTextContent('Escribe tu edad como número entero entre 14 y 100.');
    expect(button('Guardar Datos personales')).toBeDisabled();
    type('Edad', '');
    // An emptied required field says why too, instead of a silent grey button.
    expect(screen.getByRole('alert')).toHaveTextContent('Escribe tu edad como número entero entre 14 y 100.');
    expect(button('Guardar Datos personales')).toBeDisabled();
  });

  it('saves one section and keeps the drafts of the others', async () => {
    mockUpdateProfile.mockResolvedValue({ ...profile, goal: 'strength' });
    await open();

    type('Edad', '35');
    fireEvent.press(screen.getAllByRole('radio', { name: 'Fuerza' })[0]);
    await press('Guardar Objetivo');

    expect(mockUpdateProfile).toHaveBeenCalledWith({ goal: 'strength' });
    expect(screen.getByLabelText('Edad')).toHaveDisplayValue('35');
    expect(button('Guardar Datos personales')).toBeOnTheScreen();
    expect(queryButton('Guardar Objetivo')).toBeNull();
  });

  it('allows one save at a time', async () => {
    mockUpdateProfile.mockReturnValue(new Promise(() => {}));
    await open();

    type('Edad', '35');
    fireEvent.press(chip('Huevo'));
    await press('Guardar Datos personales');

    expect(button('Guardar Dieta y alergias')).toBeDisabled();
  });

  it('discards the changes of its section only', async () => {
    await open();

    type('Edad', '35');
    fireEvent.press(chip('Huevo'));
    await press('Descartar cambios de Datos personales');

    expect(screen.getByLabelText('Edad')).toHaveDisplayValue('34');
    expect(chip('Huevo')).toBeChecked();
    expect(mockUpdateProfile).not.toHaveBeenCalled();
  });

  it.each([
    ['the backend reason of a 422', new ApiError(422, 'Las alergias no son válidas'), 'Las alergias no son válidas'],
    ['a generic message otherwise', new ApiError(500, 'boom'), GENERIC_ERROR],
  ])('shows %s and keeps the draft', async (_case, error, message) => {
    mockUpdateProfile.mockRejectedValue(error);
    await open();

    fireEvent.press(chip('Huevo'));
    await press('Guardar Dieta y alergias');

    expect(screen.getByRole('alert')).toHaveTextContent(message, { exact: false });
    expect(chip('Huevo')).toBeChecked();
    expect(button('Guardar Dieta y alergias')).not.toBeDisabled();
    expect(screen.queryByText('Guardado')).toBeNull();
  });

  it('tells a coach-managed client that the coach adjusts the plan', async () => {
    mockUser = { id: 'u1', coach: { id: 'cc1', engine_plans: false } };
    await open();

    fireEvent.press(chip('Huevo'));

    expect(screen.getByText('Tu entrenador verá estos cambios y ajustará tu plan.')).toBeOnTheScreen();
    expect(screen.queryByText(PLAN_NOTICE)).toBeNull();
  });

  it('folds the sports behind «Cambiar deporte» and saves the new one', async () => {
    await open();
    expect(screen.queryByRole('radio', { name: 'Boxeo' })).toBeNull();

    await press('Cambiar deporte');
    fireEvent.press(screen.getByRole('radio', { name: 'Boxeo' }));
    expect(screen.getByText(/Sin entrenador tendrás un plan general de fuerza/)).toBeOnTheScreen();
    await press('Guardar Entrenamiento');

    expect(mockUpdateProfile).toHaveBeenCalledWith({ sport: 'boxing' });
  });

  it('names a stored sport that is no longer listed as the current one', async () => {
    mockGetProfile.mockResolvedValue({ ...profile, sport: 'skating' });
    render(<EditProfile />);
    await screen.findByLabelText('Edad');

    expect(await screen.findByText('Tu deporte actual')).toBeOnTheScreen();
    await press('Cambiar deporte');
    expect(screen.getByRole('radio', { name: 'Tu deporte actual' })).toBeSelected();
  });

  it('reloads on focus but keeps unsaved changes and says so under their section (A38)', async () => {
    await open();
    type('Edad', '50');
    expect(screen.queryByText('Tienes cambios sin guardar')).toBeNull();
    mockGetProfile.mockResolvedValue({ ...profile, weight: 70, level: 'beginner' });

    await focusAgain();

    // The edit survives; what was not touched takes the stored value.
    expect(screen.getByLabelText('Edad')).toHaveDisplayValue('50');
    expect(screen.getByLabelText('Peso (kg)')).toHaveDisplayValue('70');
    expect(screen.getByRole('radio', { name: 'Principiante' })).toBeSelected();
    // Only the dirty section says it has unsaved changes.
    expect(screen.getAllByText('Tienes cambios sin guardar')).toHaveLength(1);
    expect(button('Guardar Datos personales')).toBeOnTheScreen();
    expect(queryButton('Guardar Entrenamiento')).toBeNull();
    expect(mockUpdateProfile).not.toHaveBeenCalled();

    await press('Descartar cambios de Datos personales');
    expect(screen.getByLabelText('Edad')).toHaveDisplayValue('34');
    expect(screen.queryByText('Tienes cambios sin guardar')).toBeNull();
  });

  it('keeps the form on screen when the refresh of a new visit fails', async () => {
    await open();
    type('Edad', '50');
    mockGetProfile.mockRejectedValueOnce(new Error('offline'));

    await focusAgain();

    expect(screen.getByLabelText('Edad')).toHaveDisplayValue('50');
    expect(screen.queryByText('No hemos podido cargar esto')).toBeNull();
  });

  it('has a header whose back arrow leaves without saving (NUTRI-105)', async () => {
    await open();

    type('Edad', '50');
    fireEvent.press(button('Atrás'));

    expect(mockBack).toHaveBeenCalled();
    expect(mockUpdateProfile).not.toHaveBeenCalled();
  });

  it('returns to Perfil when opened directly (NUTRI-105)', async () => {
    mockCanGoBack = false;
    await open();

    fireEvent.press(button('Atrás'));

    expect(mockReplace).toHaveBeenCalledWith('/(app)/profile');
  });

  it('keeps the header when loading fails and lets the user retry', async () => {
    mockGetProfile.mockRejectedValueOnce(new Error('network'));
    render(<EditProfile />);

    expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
    expect(screen.getByRole('header', { name: 'Editar perfil' })).toBeOnTheScreen();
    await press('Reintentar');

    await waitFor(() => expect(screen.getByLabelText('Edad')).toHaveDisplayValue('34'));
  });

  it('sends only the changed training fields, parsed', async () => {
    await open();

    type('Días por semana', '5');
    type('Minutos por sesión', '45');
    fireEvent.press(screen.getByRole('radio', { name: 'Casa' }));
    await press('Guardar Entrenamiento');

    expect(mockUpdateProfile).toHaveBeenCalledWith({ days_per_week: 5, session_minutes: 45, equipment: 'home' });
  });

  it('sends a comma decimal body fat and rejects a decimal where an integer is needed', async () => {
    await open();

    type('Días por semana', '3,5');
    expect(screen.getByRole('alert')).toHaveTextContent('Escribe un número entero de días entre 1 y 7.');
    expect(button('Guardar Entrenamiento')).toBeDisabled();

    type('% de grasa', '18,5');
    await press('Guardar Datos personales');
    expect(mockUpdateProfile).toHaveBeenCalledWith({ body_fat_pct: 18.5 });
  });

  it('does not let an invalid section block saving another one', async () => {
    await open();

    type('Edad', '999');
    fireEvent.press(chip('Huevo'));

    expect(button('Guardar Dieta y alergias')).not.toBeDisabled();
  });

  it('drops legacy diet values only from the list that changed', async () => {
    await open();

    fireEvent.press(chip('Vegana'));
    await press('Guardar Dieta y alergias');

    // `pescetarian` goes with the rewritten list; the untouched allergies
    // (with `kiwi`) are not sent, so they stay stored.
    expect(mockUpdateProfile).toHaveBeenCalledWith({ diet_prefs: [] });
  });

  it('has nothing to save when a chip is toggled back', async () => {
    await open();

    fireEvent.press(chip('Gluten'));
    fireEvent.press(chip('Gluten'));

    expect(queryButton('Guardar Dieta y alergias')).toBeNull();
  });

  it('shows the plan notice to a coached client with engine plans', async () => {
    mockUser = { id: 'u1', coach: { id: 'cc1', engine_plans: true } };
    await open();

    fireEvent.press(chip('Huevo'));

    expect(screen.getByText(PLAN_NOTICE)).toBeOnTheScreen();
  });

  // Holds the PUT open so the athlete can act while it is in flight.
  const holdSave = () => {
    let resolve!: (value: unknown) => void;
    mockUpdateProfile.mockReturnValue(new Promise((done) => { resolve = done; }));

    return (value: unknown) => act(async () => { resolve(value); });
  };

  it('keeps what is edited while the save is in flight', async () => {
    const finish = holdSave();
    await open();

    type('Edad', '35');
    await press('Guardar Datos personales');
    type('Peso (kg)', '70'); // same section, not sent
    type('Edad', '34'); // sent field, back to the old value
    fireEvent.press(chip('Huevo')); // another section
    await finish({ ...profile, age: 35 });

    expect(screen.getByLabelText('Peso (kg)')).toHaveDisplayValue('70');
    expect(screen.getByLabelText('Edad')).toHaveDisplayValue('34');
    expect(chip('Huevo')).toBeChecked();
    expect(button('Guardar Datos personales')).toBeOnTheScreen();
  });

  // Regression: the reload of a new visit can answer before the pending PUT.
  it('shows the saved values when the athlete leaves and returns during a save', async () => {
    const finish = holdSave();
    await open();

    type('Edad', '35');
    await press('Guardar Datos personales');
    await focusAgain(); // still the old profile
    mockGetProfile.mockResolvedValue({ ...profile, age: 35 });
    await finish({ ...profile, age: 35 });

    expect(await screen.findByLabelText('Edad')).toHaveDisplayValue('35');
    expect(queryButton('Guardar Datos personales')).toBeNull();
  });

  it('forgets the confirmation and folds the sports on a new visit', async () => {
    await open();
    fireEvent.press(chip('Huevo'));
    await press('Guardar Dieta y alergias');
    await press('Cambiar deporte');

    await focusAgain();

    await screen.findByLabelText('Edad');
    expect(screen.queryByText('Guardado')).toBeNull();
    expect(button('Cambiar deporte')).toBeOnTheScreen();
  });

  it('offers to retry when there is no profile to edit', async () => {
    mockGetProfile.mockResolvedValue(null);
    render(<EditProfile />);

    expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
    expect(button('Reintentar')).toBeOnTheScreen();
  });

  it('keeps the header and shows a skeleton while the profile loads, without the form', () => {
    mockGetProfile.mockReturnValue(new Promise(() => {}));
    render(<EditProfile />);

    expect(screen.getByRole('header', { name: 'Editar perfil' })).toBeOnTheScreen();
    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
    expect(screen.queryByLabelText('Edad')).toBeNull();
    expect(queryButton('Guardar Entrenamiento')).toBeNull();
  });

  it('says to check the connection when offline and reloads on Reintentar', async () => {
    mockGetProfile.mockRejectedValueOnce(new ApiError(0, 'offline', 'offline'));
    render(<EditProfile />);

    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
    expect(screen.getByText('Comprueba tu conexión a internet y pulsa Reintentar.')).toBeOnTheScreen();
    expect(screen.queryByLabelText('Edad')).toBeNull();
    await press('Reintentar');

    await waitFor(() => expect(screen.getByLabelText('Edad')).toHaveDisplayValue('34'));
    expect(mockGetProfile).toHaveBeenCalledTimes(2);
  });
});
