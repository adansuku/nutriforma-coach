import { request } from './client';

// Mirrors RecipeSerializer::LIST_FIELDS (list view — no ingredients).
export type Recipe = {
  id: string;
  name: string;
  kcal: number;
  protein: number;
  carbs: number;
  fat: number;
  tags: string[];
  image_url: string | null;
};

export async function listRecipes(): Promise<Recipe[]> {
  return request<Recipe[]>('/recipes');
}
