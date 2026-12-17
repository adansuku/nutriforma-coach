# frozen_string_literal: true

require "rails_helper"

# NUTRI-022: ApplySubstitution rejects a meal substitution that violates
# the user's diet/allergies, as a safety net on top of GET /recipes
# already excluding forbidden options from what the client would normally
# choose from.
RSpec.describe ApplySubstitution do
  let(:user) { create(:user) }

  describe "kind: meal" do
    it "rejects a replacement recipe with a declared allergen and does not persist anything" do
      create(:profile, user: user, allergies: %w[frutos_secos])
      plan = create(:nutrition_plan, user: user)
      meal = create(:meal, nutrition_plan: plan, recipe: create(:recipe))
      almonds = create(:food, allergens: %w[frutos_secos])
      forbidden_recipe = create(:recipe)
      create(:recipe_food, recipe: forbidden_recipe, food: almonds)

      expect do
        described_class.new(user, kind: "meal", record: meal, new_id: forbidden_recipe.id).call
      end.to raise_error(ActiveRecord::RecordInvalid)

      expect(meal.reload.recipe_id).not_to eq(forbidden_recipe.id)
      expect(user.substitutions.count).to eq(0)
    end

    it "rejects a replacement that violates the declared diet" do
      create(:profile, user: user, diet_prefs: %w[vegetarian])
      plan = create(:nutrition_plan, user: user)
      meal = create(:meal, nutrition_plan: plan, recipe: create(:recipe, tags: %w[vegetarian]))
      non_vegetarian = create(:recipe, tags: [])

      expect do
        described_class.new(user, kind: "meal", record: meal, new_id: non_vegetarian.id).call
      end.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "allows a replacement that satisfies the declared restrictions" do
      create(:profile, user: user, diet_prefs: %w[vegetarian])
      plan = create(:nutrition_plan, user: user)
      meal = create(:meal, nutrition_plan: plan, recipe: create(:recipe, tags: %w[vegetarian]))
      eligible = create(:recipe, tags: %w[vegetarian])

      described_class.new(user, kind: "meal", record: meal, new_id: eligible.id).call

      expect(meal.reload.recipe_id).to eq(eligible.id)
    end

    it "does not check anything when the user has no profile" do
      plan = create(:nutrition_plan, user: user)
      meal = create(:meal, nutrition_plan: plan, recipe: create(:recipe))
      any_recipe = create(:recipe, tags: [])

      described_class.new(user, kind: "meal", record: meal, new_id: any_recipe.id).call

      expect(meal.reload.recipe_id).to eq(any_recipe.id)
    end
  end

  describe "kind: exercise" do
    it "is unaffected by diet/allergy restrictions" do
      create(:profile, user: user, allergies: %w[frutos_secos])
      plan = create(:training_plan, user: user)
      session = create(:session, training_plan: plan)
      se = create(:session_exercise, session: session, exercise: create(:exercise))
      replacement = create(:exercise)

      described_class.new(user, kind: "exercise", record: se, new_id: replacement.id).call

      expect(se.reload.exercise_id).to eq(replacement.id)
    end
  end

  # NUTRI-045 (regression): only published global items can replace a row.
  describe "replacement scope" do
    let(:organization) { create(:organization) }

    it "raises RecordNotFound for a private published recipe" do
      plan = create(:nutrition_plan, user: user)
      meal = create(:meal, nutrition_plan: plan, recipe: create(:recipe))
      private_recipe = create(:recipe, organization: organization)

      expect do
        described_class.new(user, kind: "meal", record: meal, new_id: private_recipe.id).call
      end.to raise_error(ActiveRecord::RecordNotFound)
      expect(user.substitutions.count).to eq(0)
    end

    it "raises RecordNotFound for a private published exercise" do
      session = create(:session, training_plan: create(:training_plan, user: user))
      se = create(:session_exercise, session: session, exercise: create(:exercise))
      private_exercise = create(:exercise, organization: organization)

      expect do
        described_class.new(user, kind: "exercise", record: se, new_id: private_exercise.id).call
      end.to raise_error(ActiveRecord::RecordNotFound)
      expect(se.reload.exercise_id).not_to eq(private_exercise.id)
    end

    it "raises RecordNotFound for a draft global exercise" do
      session = create(:session, training_plan: create(:training_plan, user: user))
      se = create(:session_exercise, session: session, exercise: create(:exercise))

      expect do
        described_class.new(user, kind: "exercise", record: se, new_id: create(:exercise, :draft).id).call
      end.to raise_error(ActiveRecord::RecordNotFound)
    end
  end
end
