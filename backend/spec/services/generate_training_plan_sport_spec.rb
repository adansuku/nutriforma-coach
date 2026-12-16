# frozen_string_literal: true

require "rails_helper"

# NUTRI-049: the MVP 1 engine only plans trail/road/strength and only picks
# exercises it understands — catalog sports like boxing or Hyrox must never
# leak into its plans.
RSpec.describe GenerateTrainingPlan, "sport scope" do
  def strength_exercise(name, sport)
    create(:exercise, name: name, type: "strength", sport: sport, level: "intermediate",
                      equipment: "gym", muscle_group: "legs")
  end

  def planned_names(plan)
    plan.sessions.flat_map(&:session_exercises).map { |se| Exercise.find(se.exercise_id).name }
  end

  context "with an engine-supported sport" do
    it "picks strength, general and sport-less exercises but never other sports'" do
      strength_exercise("Squat", "strength")
      strength_exercise("Goblet", "general")
      strength_exercise("Lunge", nil)
      strength_exercise("Sled push", "hyrox")
      strength_exercise("Thruster", "crossfit")
      profile = create(:profile, sport: "strength", level: "intermediate", equipment: "gym", days_per_week: 2)

      names = planned_names(described_class.new(profile.user).call)

      expect(names).to include("Squat", "Goblet", "Lunge")
      expect(names).not_to include("Sled push", "Thruster")
    end
  end

  context "with a profile without sport" do
    it "still generates a plan" do
      strength_exercise("Squat", "strength")
      profile = create(:profile, sport: nil, level: "intermediate", equipment: "gym")

      expect(described_class.new(profile.user).call).to be_persisted
    end
  end

  context "with a catalog sport the engine doesn't plan" do
    it "raises UnsupportedSport naming the sport and persists nothing" do
      profile = create(:profile, sport: "boxing")

      expect { described_class.new(profile.user).call }
        .to raise_error(described_class::UnsupportedSport, /Boxeo/)
      expect(profile.user.training_plans).to be_empty
    end
  end

  describe ".supports?" do
    it "is true for trail, road, strength and no sport; false for the rest" do
      %w[trail road strength].each { |s| expect(described_class.supports?(build(:profile, sport: s))).to be true }
      expect(described_class.supports?(build(:profile, sport: nil))).to be true
      %w[boxing padel hyrox general].each { |s| expect(described_class.supports?(build(:profile, sport: s))).to be false }
    end
  end
end
