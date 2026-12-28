# frozen_string_literal: true

require "rails_helper"

# End-to-end check against the real catalog:seed data (NUTRI-007), not
# factories — verifies the generator actually gets candidates from the seed,
# for both a fully-equipped and an equipment-limited athlete.
RSpec.describe GenerateTrainingPlan do
  # Seeded inside each example's transaction (use_transactional_fixtures), so
  # it's rolled back like any other test data and never leaks into other specs.
  before { seed_catalog! }

  def plan_for(equipment:, sport: "trail")
    profile = create(:profile, equipment: equipment, sport: sport)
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

  # NUTRI-049: the seed ships sample exercises for sports the engine doesn't
  # plan — some of them strength-type with gym gear, exactly what the
  # builder looks for — and none may end up in an MVP 1 plan.
  describe "per-sport sample exercises" do
    new_sports = %w[boxing padel hyrox crossfit cycling swimming]

    it "seeds at least 3 published exercises per new sport, with metrics of that sport" do
      new_sports.each do |sport|
        exercises = Exercise.published.where(sport: sport)
        expect(exercises.count).to be >= 3, sport
        allowed = Sport.find_by!(key: sport).metrics
        exercises.each do |exercise|
          expect(exercise.metrics).to be_present
          expect(exercise.metrics - allowed).to be_empty, exercise.name
          expect(exercise.image_url).to be_present
        end
      end
    end

    it "keeps them out of a strength profile's plan" do
      expect(Exercise.published.where(sport: new_sports, type: "strength", equipment: "gym")).to exist

      plan = plan_for(equipment: "gym", sport: "strength")

      planned = Exercise.where(id: plan.sessions.flat_map(&:session_exercises).map(&:exercise_id))
      expect(planned).to exist
      expect(planned.where(sport: new_sports)).to be_empty
    end
  end
end
