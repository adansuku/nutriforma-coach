# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1 substitutions", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  describe "POST /v1/session-exercises/:id/substitute" do
    it "overwrites the row and records a substitution event" do
      plan = create(:training_plan, user: user)
      session = create(:session, training_plan: plan)
      original = create(:exercise)
      replacement = create(:exercise)
      se = create(:session_exercise, session: session, exercise: original)

      post "/v1/session-exercises/#{se.id}/substitute",
           params: { exercise_id: replacement.id, reason: "disliked" }, headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(se.reload.exercise_id).to eq(replacement.id)
      sub = user.substitutions.last
      expect(sub.original_id).to eq(original.id)
      expect(sub.new_id).to eq(replacement.id)
      expect(sub.reason).to eq("disliked")
    end

    it "does not allow substituting another user's plan" do
      other_se = create(:session_exercise)
      post "/v1/session-exercises/#{other_se.id}/substitute",
           params: { exercise_id: create(:exercise).id }, headers: headers, as: :json

      expect(response).to have_http_status(:not_found)
    end

    it "does not allow user_a to substitute an exercise in user_b's plan" do
      user_a = user
      user_b = create(:user)
      plan_b = create(:training_plan, user: user_b)
      session_b = create(:session, training_plan: plan_b)
      se_b = create(:session_exercise, session: session_b)

      post "/v1/session-exercises/#{se_b.id}/substitute",
           params: { exercise_id: create(:exercise).id }, headers: auth_header_for(user_a), as: :json

      expect(response).to have_http_status(:not_found)
      expect(se_b.reload.exercise_id).not_to eq(nil) # untouched
    end
  end

  describe "POST /v1/meals/:id/substitute" do
    it "overwrites the row and records a substitution event" do
      plan = create(:nutrition_plan, user: user)
      original = create(:recipe)
      replacement = create(:recipe)
      meal = create(:meal, nutrition_plan: plan, recipe: original)

      post "/v1/meals/#{meal.id}/substitute",
           params: { recipe_id: replacement.id, reason: "disliked" }, headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(meal.reload.recipe_id).to eq(replacement.id)
      sub = user.substitutions.last
      expect(sub.original_id).to eq(original.id)
      expect(sub.new_id).to eq(replacement.id)
    end

    it "rejects a replacement that violates the user's declared allergies (NUTRI-022)" do
      create(:profile, user: user, allergies: %w[frutos_secos])
      plan = create(:nutrition_plan, user: user)
      meal = create(:meal, nutrition_plan: plan, recipe: create(:recipe))
      almonds = create(:food, allergens: %w[frutos_secos])
      forbidden_recipe = create(:recipe)
      create(:recipe_food, recipe: forbidden_recipe, food: almonds)

      post "/v1/meals/#{meal.id}/substitute",
           params: { recipe_id: forbidden_recipe.id }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La receta no está permitida por tu dieta o alergias declaradas")
      expect(meal.reload.recipe_id).not_to eq(forbidden_recipe.id)
    end

    it "does not allow user_a to substitute a meal in user_b's plan" do
      user_a = user
      user_b = create(:user)
      plan_b = create(:nutrition_plan, user: user_b)
      meal_b = create(:meal, nutrition_plan: plan_b)

      post "/v1/meals/#{meal_b.id}/substitute",
           params: { recipe_id: create(:recipe).id }, headers: auth_header_for(user_a), as: :json

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /v1/substitutions" do
    it "lists the user's substitutions" do
      create(:substitution, user: user)
      get "/v1/substitutions", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.size).to eq(1)
    end
  end
end
