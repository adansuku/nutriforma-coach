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
    });
  });
});
