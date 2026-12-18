# frozen_string_literal: true

require "rails_helper"

# NUTRI-029: where in-app notices are generated.
RSpec.describe "Notice generation" do
  before { seed_catalog! }

  def submit(user, week)
    ProcessCheckin.new(user, { week: week, adherence: 5, energy: 2, hunger: 2, sleep: 2 }).call
  end

  describe ProcessCheckin do
    it "notices checkin_processed with the adjustment summary for a solo athlete" do
      profile = create(:profile, goal: "lose_fat")
      create(:injury, profile: profile, area: "rodilla")

      checkin, adjustment, = submit(profile.user, 1)

      notice = profile.user.notices.sole
      expect(notice).to have_attributes(kind: "checkin_processed", dedupe_key: "checkin_processed:#{checkin.id}")
      expect(notice.payload).to include("adjustment_id" => adjustment.id, "rule" => adjustment.rule,
                                        "delta_kcal" => adjustment.delta_kcal, "notes" => adjustment.notes)
    end

    it "notices checkin_processed with a nil adjustment when nothing applied" do
      profile = create(:profile)
      allow(Rules::AdjustmentEngine).to receive(:new)
        .and_return(instance_double(Rules::AdjustmentEngine, call: Rules::Adjustment.none))

      submit(profile.user, 1)

      expect(profile.user.notices.sole.payload).to include("adjustment_id" => nil)
    end

    it "notices checkin_in_review, not checkin_processed, for a coached client" do
      link = coached_link(engine_plans: true)

      checkin, = submit(link.client, 1)

      expect(link.client.notices.sole).to have_attributes(kind: "checkin_in_review",
                                                          payload: { "checkin_id" => checkin.id })
    end

    it "marks an unread checkin_pending notice as read once the check-in is sent" do
      profile = create(:profile)
      pending = create(:notice, user: profile.user, kind: "checkin_pending", payload: { week: 1 },
                                dedupe_key: "checkin_pending:1")

      submit(profile.user, 1)

      expect(pending.reload).to be_read
      expect(profile.user.notices.unread.pluck(:kind)).to eq([ "checkin_processed" ])
    end

    it "leaves no notice when the transaction rolls back" do
      profile = create(:profile)
      allow_any_instance_of(Checkin).to receive(:adjustment).and_raise(ActiveRecord::StatementInvalid) # rubocop:disable RSpec/AnyInstance

      expect { submit(profile.user, 1) }.to raise_error(ActiveRecord::StatementInvalid)
      expect(Notice.count).to eq(0)
    end
  end

  describe Checkins::DecideReview do
    it "notices checkin_reviewed to the client with the decision" do
      link = coached_link(engine_plans: true)
      review = pending_review(link)

      described_class.new(review: review, action: "apply", decided_by: link.coach, today: Date.new(2026, 1, 12),
                          comment: "Bien").call

      expect(link.client.notices.sole).to have_attributes(kind: "checkin_reviewed",
                                                          dedupe_key: "checkin_reviewed:#{review.id}")
      expect(link.client.notices.sole.payload).to include("status" => "applied", "comment" => "Bien",
                                                          "delta_kcal" => -10)
    end

    it "notices a discard with null deltas" do
      link = coached_link(engine_plans: true)

      described_class.new(review: pending_review(link), action: "discard", decided_by: link.coach,
                          today: Date.new(2026, 1, 12)).call

      expect(link.client.notices.sole.payload).to include("status" => "discarded", "delta_kcal" => nil)
    end

    it "notices nothing when the decision fails" do
      link = coached_link(engine_plans: true)

      expect { described_class.new(review: pending_review(link), action: "bogus", decided_by: link.coach,
                                   today: Date.new(2026, 1, 12)).call }.to raise_error(described_class::Error)
      expect(Notice.count).to eq(0)
    end
  end

  describe RegenerateWeeklyPlansJob do
    it "notices plan_generated after a checkin regeneration, once per week" do
      profile = create(:profile)
      create(:checkin, user: profile.user, week: 1)

      2.times { described_class.perform_now(profile.user.id) }

      expect(profile.user.notices.sole).to have_attributes(kind: "plan_generated", payload: { "week" => 2 })
    end

    it "notices plan_adjusted_injury for an injury change" do
      profile = create(:profile)

      described_class.perform_now(profile.user.id, reason: "injury_changed")

      expect(profile.user.notices.sole.kind).to eq("plan_adjusted_injury")
    end

    it "notices nothing for a profile change" do
      profile = create(:profile)

      described_class.perform_now(profile.user.id, reason: "profile_changed")

      expect(Notice.count).to eq(0)
    end

    it "notices nothing when a coach manages the plans" do
      profile = create(:profile)
      create(:coach_client, :active, client: profile.user, engine_plans: false)
      create(:checkin, user: profile.user, week: 1)

      described_class.perform_now(profile.user.id)

      expect(Notice.count).to eq(0)
    end

    it "notices nothing when every plan was skipped for being coach-written" do
      profile = create(:profile)
      create(:checkin, user: profile.user, week: 1)
      allow(GenerateNutritionPlan).to receive(:new).and_raise(CoachPlanProtected.new(build(:nutrition_plan)))
      allow(GenerateTrainingPlan).to receive(:new).and_raise(CoachPlanProtected.new(build(:training_plan)))

      described_class.perform_now(profile.user.id)

      expect(Notice.count).to eq(0)
    end
  end
end
