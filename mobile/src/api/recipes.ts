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

// Mirrors RecipeSerializer.detail: list fields + ingredients and method.
export type RecipeFood = {
  food: { id: string; name: string; household_unit: string | null };
  quantity_g: number;
  note: string | null;
};

export type RecipeDetail = Recipe & {
  base_servings: number;
  fiber_g: number | null;
  foods: RecipeFood[];
  /** One step per line; null when the recipe has none. */
  instructions: string | null;
};

export async function getRecipe(id: string): Promise<RecipeDetail> {
  return request<RecipeDetail>(`/recipes/${id}`);
}
