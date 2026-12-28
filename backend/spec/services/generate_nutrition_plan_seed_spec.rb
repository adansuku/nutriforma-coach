# frozen_string_literal: true

require "rails_helper"

# End-to-end check against the real catalog:seed data (NUTRI-007), not
# factories — verifies the generator builds a full week of meals from the
# seeded recipe catalog.
RSpec.describe GenerateNutritionPlan do
  # Seeded inside each example's transaction (use_transactional_fixtures), so
  # it's rolled back like any other test data and never leaks into other specs.
  before { seed_catalog! }

  it "generates a full week of meals (7 days x 4 slots) with a recipe assigned" do
    profile = create(:profile)
    plan = GenerateNutritionPlan.new(profile.user).call

    expect(plan.meals.count).to eq(28) # 7 days x breakfast/lunch/dinner/snack
    expect(plan.meals).to all(have_attributes(recipe_id: be_present))
    expect(plan.meals.map(&:day).uniq.sort).to eq((1..7).to_a)
    expect(plan.meals.map(&:type).uniq.sort).to eq(%w[breakfast dinner lunch snack])
  end
end
