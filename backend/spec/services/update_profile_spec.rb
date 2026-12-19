# frozen_string_literal: true

require "rails_helper"

RSpec.describe UpdateProfile do
  include ActiveJob::TestHelper

  let(:profile) { create(:profile, goal: "lose_fat", meal_times: { "breakfast" => "07:30" }) }

  def call(attributes)
    described_class.new(profile, attributes).call
  end

  context "when the user already has a plan" do
    before { create(:training_plan, user: profile.user) }

    it "enqueues a regeneration when a generation field changes" do
      expect { call(days_per_week: 5) }
        .to have_enqueued_job(RegenerateWeeklyPlansJob).with(profile.user_id, reason: "profile_changed")
    end

    it "does not enqueue for a meal_times-only change" do
      expect { call(meal_times: { "dinner" => "20:00" }) }.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
    end

    it "does not enqueue for a food_aversions-only change (NUTRI-041)" do
      expect { call(food_aversions: "coliflor") }.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
      expect(profile.reload.food_aversions).to eq("coliflor")
    end

    it "still enqueues when food_aversions change together with a generation field" do
      expect { call(food_aversions: "coliflor", allergies: %w[gluten]) }
        .to have_enqueued_job(RegenerateWeeklyPlansJob).with(profile.user_id, reason: "profile_changed")
    end

    it "does not enqueue for a secondary_goal-only change (NUTRI-042)" do
      expect { call(secondary_goal: "10k") }.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
      expect(profile.reload.secondary_goal).to eq("10k")
    end

    it "still enqueues when secondary_goal changes together with a generation field (NUTRI-042)" do
      expect { call(secondary_goal: "10k", allergies: %w[gluten]) }
        .to have_enqueued_job(RegenerateWeeklyPlansJob).with(profile.user_id, reason: "profile_changed")
    end

    it "does not enqueue when nothing changed" do
      expect { call(goal: "lose_fat") }.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
    end
  end

  it "does not enqueue without plans" do
    expect { call(days_per_week: 5) }.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
  end

  it "merges meal_times into the stored overrides" do
    call(meal_times: { "dinner" => "20:00" })

    expect(profile.reload.meal_times).to eq("breakfast" => "07:30", "dinner" => "20:00")
  end

  it "raises RecordInvalid and saves nothing on an invalid time" do
    expect { call(goal: "strength", meal_times: { "dinner" => "25:00" }) }
      .to raise_error(ActiveRecord::RecordInvalid)
    expect(profile.reload.goal).to eq("lose_fat")
  end
end
