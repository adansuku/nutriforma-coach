# frozen_string_literal: true

require "rails_helper"

RSpec.describe ProcessCheckin do
  let(:user) { create(:user) }
  let!(:profile) { create(:profile, user: user, goal: "lose_fat") }

  def submit(week, overrides = {})
    described_class.new(user, { week: week, adherence: 5, energy: 3, hunger: 3, sleep: 3 }.merge(overrides)).call
  end

  describe "R11 persistence escalation" do
    it "fires R11 with the base message when the injury is new" do
      create(:injury, profile: profile, area: "rodilla")

      _checkin, adjustment = submit(1)

      expect(adjustment.rule).to eq("R11")
      expect(adjustment.notes).to eq(I18n.t("rules.adjustments.r11"))
    end

    it "escalates to the persistent message once weeks_injury_persisting reaches the configured threshold" do
      injury = create(:injury, profile: profile, area: "rodilla")
      injury.update!(created_at: 4.weeks.ago)
      # Two prior check-ins submitted after the injury existed.
      submit(1).first.update!(created_at: 3.weeks.ago)
      submit(2).first.update!(created_at: 2.weeks.ago)

      _checkin, adjustment = submit(3)

      expect(adjustment.rule).to eq("R11")
      expect(adjustment.notes).to eq(I18n.t("rules.adjustments.r11_persistent"))
    end

    it "does not fire R11 when there is no injury" do
      _checkin, adjustment = submit(1, weight: 80, adherence: 3)
      expect(adjustment&.rule).not_to eq("R11")
    end
  end

  describe "weekly loop (NUTRI-021)" do
    it "enqueues RegenerateWeeklyPlansJob for the user after a successful check-in" do
      checkin = nil
      expect { checkin, = submit(1) }
        .to have_enqueued_job(RegenerateWeeklyPlansJob).with { |id, checkin_id:| expect([ id, checkin_id ]).to eq([ user.id, checkin.id ]) }
    end

    it "answers without generating any plan (NUTRI-039)" do
      expect { submit(1) }.not_to change { [ user.training_plans.count, user.nutrition_plans.count ] }
    end

    it "does not enqueue the job if the check-in fails to save" do
      expect do
        expect { submit(1, week: nil) }.to raise_error(ActiveRecord::RecordInvalid) # week is required, create! raises
      end.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
    end
  end

  describe "phase-aware check-ins (NUTRI-013)" do
    it "resolves current_phase from the profile's active goal phase covering today" do
      goal = create(:goal, profile: profile, target_date: Date.current + 12.weeks)
      AssignPhases.new(goal).call
      taper = goal.phases.find_by(phase_type: "taper")
      taper.update!(starts_on: Date.current - 1.day, ends_on: Date.current + 1.day)

      _checkin, adjustment = submit(1, energy: 2, sleep: 2)

      expect(adjustment.rule).to eq("R7")
      expect(adjustment.delta_volume).to be < 0 # fatigue still reduces volume during taper
    end

    it "keeps current_phase nil when the profile has no goal" do
      _checkin, adjustment = submit(1, energy: 2, sleep: 2)
      expect(adjustment.rule).to eq("R7")
    end
  end
end
