# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: the generators expose the engine's week (#draft) without
# persisting it; #call keeps persisting that same draft.
RSpec.describe "Generator drafts" do
  before { seed_catalog! }

  let(:profile) { create(:profile, days_per_week: 3) }
  let(:user) { profile.user }

  describe GenerateTrainingPlan do
    it "#draft builds the week without writing anything" do
      draft = nil

      expect { draft = described_class.new(user).draft }.not_to change(TrainingPlan, :count)
      expect(draft.sessions.map(&:day)).to eq([ 1, 2, 3 ])
      expect(draft.sessions.flat_map(&:exercises)).not_to be_empty
    end

    it "#draft raises UnsupportedSport like #call for a coached athlete" do
      profile.update!(sport: "boxing")
      create(:coach_client, :active, client: user, engine_plans: true)

      expect { described_class.new(user).draft }.to raise_error(GenerateTrainingPlan::UnsupportedSport)
    end
  end

  describe GenerateNutritionPlan do
    it "#draft builds the week without writing anything and reports unfilled meals" do
      generator = described_class.new(user)
      draft = nil

      expect { draft = generator.draft }.not_to change(NutritionPlan, :count)
      expect(draft.meals.size + generator.unfilled_meals.size).to eq(28)
      expect(draft.target_kcal).to be_positive
    end

    # Regression: a coach's plan (NUTRI-048) may have no targets; the next
    # generated week used to fail multiplying nil.
    it "calculates from scratch when the previous plan has no targets" do
      create(:nutrition_plan, user: user, week: 1, target_kcal: nil, protein: nil, carbs: nil, fat: nil, origin: "coach")

      plan = described_class.new(user, delta_kcal_pct: 0.05).call

      expect(plan.week).to eq(2)
      expect(plan.target_kcal).to be_positive
    end
  end
end
