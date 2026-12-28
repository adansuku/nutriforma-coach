# frozen_string_literal: true

require "rails_helper"

# NUTRI-049: the MVP 1 engine only plans trail, road, strength and gym (as
# strength) and only picks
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

  # NUTRI-115: gym is planned as strength, from the same exercises.
  context "with a gym profile" do
    def gym_like_profile(sport)
      create(:profile, sport: sport, level: "intermediate", equipment: "gym", days_per_week: 4, session_minutes: 70)
    end

    def week_of(user)
      described_class.new(user).call.sessions.order(:day).map do |session|
        rows = session.session_exercises.order(:position).map { |row| row.slice(:exercise_id, :sets, :reps, :rpe, :rest_seconds) }
        [ session.day, session.type, session.duration_minutes, rows ]
      end
    end

    before do
      strength_exercise("Squat", "strength")
      strength_exercise("Goblet", "general")
      strength_exercise("Sled push", "hyrox")
    end

    it "generates the same week as strength without a coach" do
      week = week_of(gym_like_profile("gym").user)

      expect(week).to eq(week_of(gym_like_profile("strength").user))
      expect(week.map(&:second)).to eq(%w[strength] * 4)
      expect(week.flat_map(&:last)).to be_present
    end

    it "generates it for a coached client too, as a sport the engine supports" do
      users = %w[gym strength].map do |sport|
        gym_like_profile(sport).user.tap { |user| create(:coach_client, :active, client: user, engine_plans: true) }
      end

      expect(described_class.plannable?(users.first)).to be true
      expect(week_of(users.first)).to eq(week_of(users.last))
    end
  end

  # NUTRI-114: unreviewed catalog content is for coaches, not for the engine.
  it "never picks an exercise that is not an engine candidate" do
    strength_exercise("Squat", "strength")
    strength_exercise("Unreviewed", "strength").update!(engine_candidate: false)
    profile = create(:profile, sport: "strength", level: "intermediate", equipment: "gym", days_per_week: 2)

    expect(planned_names(described_class.new(profile.user).call).uniq).to eq([ "Squat" ])
  end

  context "with a profile without sport" do
    it "still generates a plan" do
      strength_exercise("Squat", "strength")
      profile = create(:profile, sport: nil, level: "intermediate", equipment: "gym")

      expect(described_class.new(profile.user).call).to be_persisted
    end
  end

  context "with a catalog sport the engine doesn't plan and an active coach link" do
    [ false, true ].each do |engine_plans|
      it "raises UnsupportedSport naming the sport and persists nothing (engine_plans: #{engine_plans})" do
        profile = create(:profile, sport: "boxing")
        create(:coach_client, :active, client: profile.user, engine_plans: engine_plans)

        expect { described_class.new(profile.user).call }
          .to raise_error(described_class::UnsupportedSport, /Boxeo/)
        expect(profile.user.training_plans).to be_empty
      end
    end
  end

  # NUTRI-108: without a coach, the closest generic plan.
  context "with a catalog sport the engine doesn't plan and no active coach link" do
    before do
      strength_exercise("Squat", "strength")
      strength_exercise("Goblet", "general")
      strength_exercise("Lunge", nil)
      strength_exercise("Jab squat", "boxing")
      strength_exercise("Court lunge", "padel")
      strength_exercise("Sled push", "hyrox")
      create(:exercise, name: "Press", sport: "general", level: "intermediate", equipment: "gym",
                        muscle_group: "chest")
      create(:exercise, name: "Shadow boxing", type: "technique", sport: "boxing", level: "intermediate",
                        equipment: "gym")
    end

    %w[boxing padel].each do |sport|
      it "gives a #{sport} athlete only strength sessions, without other sports' exercises" do
        profile = create(:profile, sport: sport, level: "intermediate", equipment: "gym", days_per_week: 3)

        plan = described_class.new(profile.user).call

        expect(plan.sessions.map(&:type)).to eq(%w[strength strength strength])
        expect(planned_names(plan).uniq).to contain_exactly("Squat", "Goblet", "Lunge", "Press")
      end

      it "respects the injuries of a #{sport} athlete" do
        profile = create(:profile, sport: sport, level: "intermediate", equipment: "gym")
        create(:injury, profile: profile, area: "rodilla") # maps to legs

        expect(planned_names(described_class.new(profile.user).call).uniq).to eq([ "Press" ])
      end
    end

    it "also applies while a coach invitation is still pending" do
      profile = create(:profile, sport: "boxing")
      create(:coach_client, client: profile.user)

      expect(described_class.new(profile.user).call).to be_persisted
    end

    it "also applies once the coach link is archived" do
      profile = create(:profile, sport: "boxing")
      create(:coach_client, :active, :archived, client: profile.user)

      expect(described_class.new(profile.user).call).to be_persisted
    end
  end

  describe ".plannable?" do
    it "is true for a supported sport with a coach, and for any sport without one" do
      coached = create(:profile, sport: "trail")
      create(:coach_client, :active, client: coached.user)

      expect(described_class.plannable?(coached.user)).to be true
      expect(described_class.plannable?(create(:profile, sport: "padel").user)).to be true
    end

    it "is false for a coached unsupported sport and without a profile" do
      coached = create(:profile, sport: "padel")
      create(:coach_client, :active, client: coached.user, engine_plans: true)

      expect(described_class.plannable?(coached.user)).to be false
      expect(described_class.plannable?(create(:user))).to be false
    end
  end

  describe ".supports?" do
    it "is true for gym, trail, road, strength and no sport; false for the rest" do
      %w[gym trail road strength].each { |s| expect(described_class.supports?(build(:profile, sport: s))).to be true }
      expect(described_class.supports?(build(:profile, sport: nil))).to be true
      %w[boxing padel hyrox general].each { |s| expect(described_class.supports?(build(:profile, sport: s))).to be false }
    end
  end
end
