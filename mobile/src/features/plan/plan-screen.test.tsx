import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Plan from '@/app/(app)/plan';
import * as plansApi from '@/api/plans';
import * as exercisesApi from '@/api/exercises';
import * as recipesApi from '@/api/recipes';
import * as substitutionsApi from '@/api/substitutions';

jest.mock('@/api/plans');
jest.mock('@/api/exercises');
jest.mock('@/api/recipes');
jest.mock('@/api/substitutions');

const mockLatestTrainingPlan = plansApi.latestTrainingPlan as jest.Mock;
const mockLatestNutritionPlan = plansApi.latestNutritionPlan as jest.Mock;
const mockListExercises = exercisesApi.listExercises as jest.Mock;
const mockListRecipes = recipesApi.listRecipes as jest.Mock;
const mockSubstituteExercise = substitutionsApi.substituteExercise as jest.Mock;
const mockSubstituteMeal = substitutionsApi.substituteMeal as jest.Mock;

const trainingPlan = {
  id: 't1', starts_on: '2026-01-05', week: 1, status: 'active',
  sessions: [{
    id: 's1', day: 1, type: 'Fuerza', duration_minutes: 45,
    exercises: [{
      session_exercise_id: 'se1',
      exercise: { id: 'e1', name: 'Sentadilla', muscle_group: 'legs' },
      sets: 4, reps: '8', rpe: 7,
    }],
  }],
};

const nutritionPlan = {
  id: 'n1', week: 1, target_kcal: 2200, protein: 150, carbs: 220, fat: 70,
  meals: [{ id: 'm1', day: 1, type: 'Comida', recipe: { id: 'r1', name: 'Ensalada de pollo', tags: [] } }],
};

describe('Plan screen substitution', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockLatestTrainingPlan.mockResolvedValue(trainingPlan);
    mockLatestNutritionPlan.mockResolvedValue(nutritionPlan);
  });

  it('expanding an exercise loads alternatives filtered by muscle_group', async () => {
    mockListExercises.mockResolvedValue([
      { id: 'e2', name: 'Zancada', type: 'strength', muscle_group: 'legs', equipment: null, sport: null, level: null, video_url: null, image_url: null },
    ]);

    render(<Plan />);
    await waitFor(() => expect(screen.getByText('Sentadilla')).toBeTruthy());

    fireEvent.press(screen.getAllByText('Sustituir')[0]);

    await waitFor(() => expect(screen.getByText('Zancada')).toBeTruthy());
    expect(mockListExercises).toHaveBeenCalledWith({ muscle_group: 'legs' });
  });

  it('confirming an exercise substitution calls substituteExercise and refetches the plan', async () => {
    mockListExercises.mockResolvedValue([
      { id: 'e2', name: 'Zancada', type: 'strength', muscle_group: 'legs', equipment: null, sport: null, level: null, video_url: null, image_url: null },
    ]);
    mockSubstituteExercise.mockResolvedValue({ substitution_id: 'sub1' });

    render(<Plan />);
    await waitFor(() => expect(screen.getByText('Sentadilla')).toBeTruthy());

    fireEvent.press(screen.getAllByText('Sustituir')[0]);
    await waitFor(() => expect(screen.getByText('Zancada')).toBeTruthy());

    fireEvent.press(screen.getByText('Zancada'));
    fireEvent.press(screen.getByText('Confirmar'));

    await waitFor(() =>
      expect(mockSubstituteExercise).toHaveBeenCalledWith('se1', { exercise_id: 'e2', reason: undefined }),
    );
    await waitFor(() => expect(mockLatestTrainingPlan).toHaveBeenCalledTimes(2));
  });

  it('confirming a meal substitution calls substituteMeal and refetches the plan', async () => {
    mockListRecipes.mockResolvedValue([
      { id: 'r2', name: 'Bowl de arroz', kcal: 500, protein: 30, carbs: 60, fat: 12, tags: [] },
    ]);
    mockSubstituteMeal.mockResolvedValue({ substitution_id: 'sub2' });

    render(<Plan />);
    await waitFor(() => expect(screen.getByText('Ensalada de pollo')).toBeTruthy());

    fireEvent.press(screen.getAllByText('Sustituir')[1]);
    await waitFor(() => expect(screen.getByText('Bowl de arroz')).toBeTruthy());

    fireEvent.press(screen.getByText('Bowl de arroz'));
    fireEvent.press(screen.getByText('Confirmar'));

    await waitFor(() =>
      expect(mockSubstituteMeal).toHaveBeenCalledWith('m1', { recipe_id: 'r2', reason: undefined }),
    );
    await waitFor(() => expect(mockLatestNutritionPlan).toHaveBeenCalledTimes(2));
  });

  it('shows a message when there are no alternatives available', async () => {
    mockListExercises.mockResolvedValue([]);

    render(<Plan />);
    await waitFor(() => expect(screen.getByText('Sentadilla')).toBeTruthy());

    fireEvent.press(screen.getAllByText('Sustituir')[0]);

    await waitFor(() => expect(screen.getByText('No hay alternativas disponibles.')).toBeTruthy());
    expect(screen.queryByText('Confirmar')).toBeNull();
  });

  it('shows a generic error message when the substitution fails', async () => {
    mockListExercises.mockResolvedValue([
      { id: 'e2', name: 'Zancada', type: 'strength', muscle_group: 'legs', equipment: null, sport: null, level: null, video_url: null, image_url: null },
    ]);
    mockSubstituteExercise.mockRejectedValue(new Error('network'));

    render(<Plan />);
    await waitFor(() => expect(screen.getByText('Sentadilla')).toBeTruthy());

    fireEvent.press(screen.getAllByText('Sustituir')[0]);
    await waitFor(() => expect(screen.getByText('Zancada')).toBeTruthy());

    fireEvent.press(screen.getByText('Zancada'));
    fireEvent.press(screen.getByText('Confirmar'));

    await waitFor(() =>
      expect(screen.getByText('No pudimos sustituir el ejercicio. Inténtalo de nuevo.')).toBeTruthy(),
    );
  });
});
