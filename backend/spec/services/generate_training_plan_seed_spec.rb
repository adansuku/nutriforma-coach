# frozen_string_literal: true

require "rails_helper"

# End-to-end check against the real catalog:seed data (NUTRI-007), not
# factories — verifies the generator actually gets candidates from the seed,
# for both a fully-equipped and an equipment-limited athlete.
RSpec.describe GenerateTrainingPlan do
  # Seeded inside each example's transaction (use_transactional_fixtures), so
  # it's rolled back like any other test data and never leaks into other specs.
  before { seed_catalog! }

  def plan_for(equipment:)
    profile = create(:profile, equipment: equipment)
    GenerateTrainingPlan.new(profile.user).call
  end

  context "with gym equipment" do
    it "generates a plan with strength exercises populated" do
      plan = plan_for(equipment: "gym")

      strength_sessions = plan.sessions.where(type: "strength")
      expect(strength_sessions).not_to be_empty
      expect(strength_sessions.flat_map(&:session_exercises)).not_to be_empty
    end
  end

  context "with home equipment (limited gear)" do
    it "still generates a plan with strength exercises populated" do
      plan = plan_for(equipment: "home")

      strength_sessions = plan.sessions.where(type: "strength")
      expect(strength_sessions).not_to be_empty
      expect(strength_sessions.flat_map(&:session_exercises)).not_to be_empty
    end
  end
end
