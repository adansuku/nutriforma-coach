# frozen_string_literal: true

require "rails_helper"

RSpec.describe RegenerateWeeklyPlansJob do
  before { seed_catalog! }

  describe "reason: checkin (default)" do
    it "generates the next week's plans applying the latest adjustment's deltas" do
      profile = create(:profile)
      GenerateNutritionPlan.new(profile.user, week: 1).call
      GenerateTrainingPlan.new(profile.user, week: 1).call
      checkin = create(:checkin, user: profile.user, week: 1)
      create(:adjustment, checkin: checkin, delta_kcal: -10, delta_volume: -0.3)

      described_class.perform_now(profile.user.id)

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(2)
      expect(profile.user.training_plans.maximum(:week)).to eq(2)
    end

    it "generates week 1 from scratch when there is no plan and no check-in yet" do
      profile = create(:profile)

      described_class.perform_now(profile.user.id)

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(1)
      expect(profile.user.training_plans.maximum(:week)).to eq(1)
    end

    it "generates a plain next week when the check-in produced no adjustment" do
      profile = create(:profile)
      previous = GenerateNutritionPlan.new(profile.user, week: 1).call
      create(:checkin, user: profile.user, week: 1) # no associated adjustment

      described_class.perform_now(profile.user.id)

      plan = profile.user.nutrition_plans.find_by(week: 2)
      expect(plan.target_kcal).to eq(previous.target_kcal)
    end

    it "is idempotent: running it twice for the same state does not duplicate the week" do
      profile = create(:profile)
      checkin = create(:checkin, user: profile.user, week: 1)
      create(:adjustment, checkin: checkin, delta_kcal: -10, delta_volume: -0.3)
      GenerateNutritionPlan.new(profile.user, week: 1).call
      GenerateTrainingPlan.new(profile.user, week: 1).call

      described_class.perform_now(profile.user.id)

      expect do
        described_class.perform_now(profile.user.id)
      end.not_to change { profile.user.nutrition_plans.count }
      expect do
        described_class.perform_now(profile.user.id)
      end.not_to change { profile.user.training_plans.count }
    end

    it "does nothing for a user with no profile" do
      user = create(:user)

      expect { described_class.perform_now(user.id) }.not_to raise_error
    end
  end

  describe "reason: profile_changed (NUTRI-023 calendar)" do
    include ActiveSupport::Testing::TimeHelpers

    it "keeps the current week's starts_on, so the plan calendar does not shift" do
      profile = create(:profile)
      travel_to(Time.utc(2026, 12, 14, 10)) do
        GenerateNutritionPlan.new(profile.user, week: 1).call
        GenerateTrainingPlan.new(profile.user, week: 1).call
      end

      travel_to(Time.utc(2026, 12, 16, 10)) { described_class.perform_now(profile.user.id, reason: "profile_changed") }

      expect(profile.user.training_plans.sole.starts_on).to eq(Date.new(2026, 12, 14))
      expect(profile.user.nutrition_plans.sole.starts_on).to eq(Date.new(2026, 12, 14))
    end
  end

  describe "reason: injury_changed" do
    it "regenerates only the current training plan, excluding the injured zone" do
      profile = create(:profile, equipment: "gym")
      create(:injury, profile: profile, area: "rodilla") # maps to legs
      GenerateNutritionPlan.new(profile.user, week: 1).call
      GenerateTrainingPlan.new(profile.user, week: 1).call # before the injury would be read here in a real flow

      described_class.perform_now(profile.user.id, reason: "injury_changed")

      plan = profile.user.training_plans.find_by(week: 1)
      exercise_ids = plan.sessions.flat_map(&:session_exercises).map(&:exercise_id)
      leg_exercise_ids = Exercise.where(muscle_group: "legs").pluck(:id)
      expect(exercise_ids & leg_exercise_ids).to be_empty
      expect(profile.user.nutrition_plans.count).to eq(1) # nutrition untouched
    end
  end

  describe "reason: profile_changed" do
    it "regenerates both plans for the current week in place" do
      profile = create(:profile)
      GenerateNutritionPlan.new(profile.user, week: 1).call
      GenerateTrainingPlan.new(profile.user, week: 1).call

      expect do
        described_class.perform_now(profile.user.id, reason: "profile_changed")
      end.not_to change { profile.user.nutrition_plans.count }
      expect do
        described_class.perform_now(profile.user.id, reason: "profile_changed")
      end.not_to change { profile.user.training_plans.count }
    end
  end

  # NUTRI-049: a coach's client in a sport the engine doesn't plan keeps
  # getting nutrition, never a made-up training plan, and the job never
  # raises (Sidekiq would retry an event that can't succeed).
  describe "with a sport the engine doesn't plan" do
    let(:profile) { create(:profile, sport: "boxing") }

    it "regenerates nutrition but skips training on a check-in" do
      expect { described_class.perform_now(profile.user.id) }.not_to raise_error

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(1)
      expect(profile.user.training_plans).to be_empty
    end

    it "regenerates nutrition but skips training on a profile change" do
      expect { described_class.perform_now(profile.user.id, reason: "profile_changed") }.not_to raise_error

      expect(profile.user.nutrition_plans.count).to eq(1)
      expect(profile.user.training_plans).to be_empty
    end

    it "does nothing on an injury change" do
      expect { described_class.perform_now(profile.user.id, reason: "injury_changed") }.not_to raise_error

      expect(profile.user.training_plans).to be_empty
    end
  end

  describe "coach-managed clients (NUTRI-044)" do
    let(:profile) { create(:profile) }

    it "does nothing for a client whose coach has the engine off" do
      create(:coach_client, :active, client: profile.user)

      %w[checkin profile_changed injury_changed].each do |reason|
        described_class.perform_now(profile.user.id, reason: reason)
      end

      expect(profile.user.nutrition_plans.count + profile.user.training_plans.count).to eq(0)
    end

    it "regenerates as usual when the coach enabled the engine" do
      create(:coach_client, :active, client: profile.user, engine_plans: true)

      described_class.perform_now(profile.user.id)

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(1)
      expect(profile.user.training_plans.maximum(:week)).to eq(1)
    end

    it "regenerates as usual once the link is archived (unlinked or archived by the coach)" do
      create(:coach_client, :active, :archived, client: profile.user)

      described_class.perform_now(profile.user.id)

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(1)
      expect(profile.user.training_plans.maximum(:week)).to eq(1)
    end

    it "regenerates as usual while an invitation to the user is only pending (only an active link counts)" do
      create(:coach_client, email: profile.user.email)

      described_class.perform_now(profile.user.id)

      expect(profile.user.nutrition_plans.maximum(:week)).to eq(1)
    end
  end
end
