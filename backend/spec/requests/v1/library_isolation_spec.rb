# frozen_string_literal: true

require "rails_helper"

# NUTRI-045 (regression): an organization's private library items, even
# published, never reach the athlete-facing catalog or substitutions.
RSpec.describe "Private library isolation in the athlete API", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }
  let(:organization) { create(:organization) }

  describe "GET /v1/exercises" do
    it "never lists a private exercise" do
      create(:exercise, name: "Global squat")
      create(:exercise, name: "Private squat", organization: organization)

      get "/v1/exercises", headers: headers

      names = response.parsed_body.map { |e| e["name"] }
      expect(names).to include("Global squat")
      expect(names).not_to include("Private squat")
    end

    it "returns 404 for a private exercise" do
      exercise = create(:exercise, organization: organization)

      get "/v1/exercises/#{exercise.id}", headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /v1/recipes" do
    it "never lists a private recipe" do
      create(:recipe, name: "Global lentils")
      create(:recipe, name: "Private lentils", organization: organization)

      get "/v1/recipes", headers: headers

      names = response.parsed_body.map { |r| r["name"] }
      expect(names).to include("Global lentils")
      expect(names).not_to include("Private lentils")
    end

    it "never lists a private recipe to a user with diet restrictions either" do
      create(:profile, user: user, diet_prefs: %w[vegetarian])
      create(:recipe, name: "Private salad", tags: %w[vegetarian], organization: organization)

      get "/v1/recipes", headers: headers

      expect(response.parsed_body.map { |r| r["name"] }).not_to include("Private salad")
    end

    it "returns 404 for a private recipe" do
      recipe = create(:recipe, organization: organization)

      get "/v1/recipes/#{recipe.id}", headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /v1/session-exercises/:id/substitute" do
    let(:original) { create(:exercise) }
    let(:session_exercise) do
      plan = create(:training_plan, user: user)
      create(:session_exercise, session: create(:session, training_plan: plan), exercise: original)
    end

    def substitute(exercise_id)
      post "/v1/session-exercises/#{session_exercise.id}/substitute",
           params: { exercise_id: exercise_id }, headers: headers, as: :json
    end

    it "rejects a private published exercise with 404 and changes nothing" do
      substitute(create(:exercise, organization: organization).id)

      expect(response).to have_http_status(:not_found)
      expect(session_exercise.reload.exercise_id).to eq(original.id)
      expect(user.substitutions).to be_empty
    end

    it "rejects a draft global exercise with 404" do
      substitute(create(:exercise, :draft).id)

      expect(response).to have_http_status(:not_found)
      expect(session_exercise.reload.exercise_id).to eq(original.id)
    end

    it "rejects an unknown exercise id with 404" do
      substitute(SecureRandom.uuid)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /v1/meals/:id/substitute" do
    let(:original) { create(:recipe) }
    let(:meal) { create(:meal, nutrition_plan: create(:nutrition_plan, user: user), recipe: original) }

    def substitute(recipe_id)
      post "/v1/meals/#{meal.id}/substitute", params: { recipe_id: recipe_id }, headers: headers, as: :json
    end

    it "rejects a private published recipe with 404 and changes nothing" do
      substitute(create(:recipe, organization: organization).id)

      expect(response).to have_http_status(:not_found)
      expect(meal.reload.recipe_id).to eq(original.id)
      expect(user.substitutions).to be_empty
    end

    it "rejects a draft global recipe with 404" do
      substitute(create(:recipe, :draft).id)

      expect(response).to have_http_status(:not_found)
      expect(meal.reload.recipe_id).to eq(original.id)
    end

    it "rejects an unknown recipe id with 404" do
      substitute(SecureRandom.uuid)

      expect(response).to have_http_status(:not_found)
    end
  end
end
