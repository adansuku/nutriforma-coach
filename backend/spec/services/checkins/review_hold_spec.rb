# frozen_string_literal: true

require "rails_helper"

# NUTRI-061: a coached client's check-in is held until the coach decides.
RSpec.describe ProcessCheckin, "with a coach" do
  def submit(user, week)
    described_class.new(user, { week: week, adherence: 5, energy: 2, hunger: 2, sleep: 2 }).call
  end

  [ true, false ].each do |engine_plans|
    it "changes nothing until decided (engine_plans #{engine_plans})" do
      link = coached_link(engine_plans: engine_plans)
      create(:injury, profile: link.client.profile, area: "rodilla")

      checkin, adjustment, review = nil
      expect { checkin, adjustment, review = submit(link.client, 1) }
        .not_to have_enqueued_job(RegenerateWeeklyPlansJob)

      expect(adjustment).to be_nil
      expect(Adjustment.count).to eq(0)
      expect(review).to have_attributes(status: "proposed", rule: "R11", coach_client: link, checkin: checkin,
                                        notes: I18n.t("rules.adjustments.r11"))
    end
  end

  it "opens a review with zero deltas when the engine proposes nothing" do
    link = coached_link(engine_plans: true)
    allow(Rules::AdjustmentEngine).to receive(:new).and_return(instance_double(Rules::AdjustmentEngine,
                                                                               call: Rules::Adjustment.none))

    _checkin, _adjustment, review = submit(link.client, 1)

    expect(review).to have_attributes(rule: nil, delta_kcal: 0, delta_volume: 0.0, notes: nil, status: "proposed")
  end

  it "supersedes the client's older pending reviews" do
    link = coached_link(engine_plans: true)
    first = submit(link.client, 1).last
    second = submit(link.client, 2).last

    expect(first.reload.status).to eq("superseded")
    expect(second.status).to eq("proposed")
  end

  it "keeps the solo flow: no review, adjustment stored, job enqueued" do
    user = create(:user)
    create(:injury, profile: create(:profile, user: user), area: "rodilla")

    review = nil
    expect { review = submit(user, 1).last }
      .to have_enqueued_job(RegenerateWeeklyPlansJob).with(user.id, checkin_id: kind_of(String))

    expect(review).to be_nil
    expect(Adjustment.count).to eq(1)
    expect(CheckinReview.count).to eq(0)
  end

  describe "deciding after a newer check-in replaced the pending one" do
    include ActiveJob::TestHelper

    before { seed_catalog! }

    it "refuses the old review and plans the week after the new check-in from the last plan" do
      link = coached_link(engine_plans: true)
      previous = GenerateNutritionPlan.new(link.client, week: 1).call
      old = submit(link.client, 1).last
      current = submit(link.client, 2).last
      current.update!(rule: "R2", delta_kcal: -10)
      decide = lambda do |review|
        Checkins::DecideReview.new(review: review, action: "apply", decided_by: link.coach, today: Date.current).call
      end

      expect { decide.call(old) }.to raise_error(Checkins::DecideReview::Error) { |e| expect(e.code).to eq("not_pending") }

      perform_enqueued_jobs { decide.call(current) }

      plans = link.client.nutrition_plans.order(:week)
      expect(plans.map(&:week)).to eq([ 1, 3 ])
      expect(plans.last.target_kcal).to be < previous.target_kcal
    end
  end

  describe "unlinking" do
    it "discards the pending review and regenerates for the now solo athlete" do
      link = coached_link(engine_plans: true)
      review = submit(link.client, 1).last

      expect { ManageCoachClient.new(link).archive! }
        .to have_enqueued_job(RegenerateWeeklyPlansJob).with(link.client_id)

      expect(review.reload).to have_attributes(status: "discarded", comment: nil, decided_by: nil)
      expect(review.decided_at).to be_present
    end

    it "enqueues nothing without pending reviews" do
      link = coached_link(engine_plans: true)

      expect { ManageCoachClient.new(link).archive! }.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
    end
  end
end
