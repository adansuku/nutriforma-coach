import React from 'react';
import { fireEvent, render, screen } from '@testing-library/react-native';
import { OnboardingWizard } from '@/features/onboarding/wizard';

function next() {
  fireEvent.press(screen.getByText('Siguiente'));
}

function answer(label: string) {
  fireEvent.press(screen.getByText(label));
  next();
}

describe('OnboardingWizard', () => {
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

  it('accepts a comma decimal in the numeric fields', () => {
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
    answer('Trail');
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

  it('submits the profile after the optional questions', () => {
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
    answer('Trail');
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
  function reachDietStep() {
    answer('Hombre');
    fireEvent.changeText(screen.getByLabelText('Edad'), '30');
    next();
    fireEvent.changeText(screen.getByLabelText('Peso (kg)'), '75');
    next();
    fireEvent.changeText(screen.getByLabelText('Altura (cm)'), '175');
    next();
    answer('Perder grasa');
    answer('Trail');
    answer('Principiante');
    fireEvent.changeText(screen.getByLabelText('Días por semana'), '4');
    next();
    fireEvent.changeText(screen.getByLabelText('Minutos por sesión'), '45');
    next();
    answer('Casa');
    next();
  }

  it('sends the chosen diet and allergies as arrays of closed values', () => {
    const onSubmit = jest.fn();
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} />);
    reachDietStep();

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

  it('removes a value when its chip is pressed again', () => {
    const onSubmit = jest.fn();
    render(<OnboardingWizard submitLabel="Crear mi plan" onSubmit={onSubmit} />);
    reachDietStep();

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
});
