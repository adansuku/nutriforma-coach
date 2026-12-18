# frozen_string_literal: true

require "rails_helper"

RSpec.describe Checkins::DecideReview do
  let(:today) { Date.new(2026, 1, 12) }
  let(:link) { coached_link(engine_plans: true) }
  let(:review) { pending_review(link) }

  def decide(target = review, action: "apply", **options)
    described_class.new(review: target, action: action, decided_by: target.coach_client.coach, today: today,
                        **options).call
  end

  def error_code
    yield
    nil
  rescue described_class::Error => e
    e.code
  end

  describe "with the engine planning" do
    it "applies the proposal and regenerates that check-in's week" do
      result = nil
      expect { result = decide(comment: "  Buen trabajo  ") }
        .to have_enqueued_job(RegenerateWeeklyPlansJob).with(link.client_id, checkin_id: review.checkin_id)

      expect(result).to have_attributes(effect: :regeneration, operation: nil)
      expect(result.adjustment).to have_attributes(delta_kcal: -10, delta_volume: -0.3, rule: "R2",
                                                   notes: "Engine note", date: review.checkin.date)
      expect(review.reload).to have_attributes(status: "applied", comment: "Buen trabajo", decided_by: link.coach)
    end

    it "modifies with the coach's values" do
      result = decide(action: "modify", kcal_pct: "5", volume_pct: "-20")

      expect(result.adjustment).to have_attributes(delta_kcal: 5, delta_volume: -0.2,
                                                   notes: I18n.t("checkin_reviews.modified_note"))
      expect(review.reload).to have_attributes(status: "modified", delta_kcal: -10)
    end

    it "discards without an adjustment and still regenerates" do
      expect { decide(action: "discard") }.to have_enqueued_job(RegenerateWeeklyPlansJob)

      expect(Adjustment.count).to eq(0)
      expect(review.reload.status).to eq("discarded")
    end

    it "records no adjustment when there is no proposal and nothing to change" do
      empty = pending_review(link, rule: nil, delta_kcal: 0, delta_volume: 0.0)

      expect(decide(empty).adjustment).to be_nil
      expect(decide(pending_review(link, rule: nil, week: 2), action: "modify").adjustment).to be_nil
    end
  end

  describe "errors" do
    it "rejects bad input without changing anything" do
      expect(error_code { decide(action: "nope") }).to eq("invalid_action")
      expect(error_code { decide(action: "modify", kcal_pct: 21) }).to eq("invalid_kcal_pct")
      expect(error_code { decide(action: "modify", kcal_pct: "2.5") }).to eq("invalid_kcal_pct")
      expect(error_code { decide(action: "modify", volume_pct: -61) }).to eq("invalid_volume_pct")
      expect(error_code { decide(action: "modify", volume_pct: 31) }).to eq("invalid_volume_pct")
      expect(error_code { decide(comment: "a" * 1001) }).to eq("comment_too_long")
      expect(review.reload.status).to eq("proposed")
    end

    it "only decides a pending review of an active link" do
      decide(action: "discard")
      expect(error_code { decide }).to eq("not_pending")

      other = pending_review(link, week: 2)
      link.update!(status: "archived")
      expect(error_code { decide(other) }).to eq("link_inactive")
    end
  end

  describe "with the coach planning (next 7 days)" do
    let(:link) { coached_link(engine_plans: false) }
    let(:nutrition) { create(:nutrition_plan, user: link.client, starts_on: today) }
    let(:training) { create(:training_plan, user: link.client, starts_on: today) }
    # Day 1 is today (outside the window), day 2 tomorrow, day 8 today + 7.
    let!(:today_meal) { create(:meal, nutrition_plan: nutrition, day: 1) }
    let!(:meal) { create(:meal, nutrition_plan: nutrition, day: 2, servings: 2.0) }
    let!(:done_meal) { create(:meal, nutrition_plan: nutrition, day: 2, type: "dinner") }
    let!(:strength) { create(:session, training_plan: training, day: 8) }
    let!(:sets) { create(:session_exercise, session: strength, sets: 4) }
    let!(:done_sets) { create(:session_exercise, session: strength, sets: 4, position: 2) }
    let!(:cardio) { create(:session, training_plan: training, day: 3, duration_minutes: 40) }
    let!(:done_session) { create(:session, training_plan: training, day: 4, duration_minutes: 40) }

    before do
      create(:completion, user: link.client, kind: "meal", entity_id: done_meal.id)
      create(:completion, user: link.client, kind: "session", entity_id: done_session.id)
      create(:completion, user: link.client, kind: "exercise", entity_id: done_sets.id)
    end

    def values
      [ today_meal, meal, done_meal, sets, done_sets, cardio, done_session ].map(&:reload)
      [ today_meal.servings, meal.servings, done_meal.servings, sets.sets, done_sets.sets,
        cardio.duration_minutes, done_session.duration_minutes, nutrition.reload.target_kcal, nutrition.protein ]
    end

    it "scales what is pending as one operation and undo restores it" do
      before_values = values
      result = nil
      expect { result = decide }.not_to have_enqueued_job(RegenerateWeeklyPlansJob)

      expect(result.effect).to eq(:calendar_adjusted)
      expect(result.counts).to eq(meals: 1, sessions: 2, nutrition_plans: 1)
      expect(result.operation).to have_attributes(kind: "adjustment", starts_on: today + 1, ends_on: today + 7,
                                                  performed_by: link.coach)
      expect(review.reload.calendar_operation).to eq(result.operation)
      expect(values).to eq([ 1.0, 1.8, 1.0, 3, 4, 28, 40, 2106, 151 ])
      expect(CalendarOperationSerializer.call(result.operation)).to include(reapplicable: false)
      expect(CalendarOperationSerializer.call(result.operation)[:counts][:changed]).to eq(3)

      undone = Calendar::UndoOperation.new(organization: link.organization, coach_client: link).call

      expect(undone.report[:restored]).to eq(sessions: 2, meals: 1)
      expect(values).to eq(before_values)
      expect(review.reload.status).to eq("applied")
    end

    it "keeps items completed after the adjustment on undo" do
      decide
      create(:completion, user: link.client, kind: "meal", entity_id: meal.id)

      report = Calendar::UndoOperation.new(organization: link.organization, coach_client: link).call.report

      expect(meal.reload.servings).to eq(1.8)
      expect(report[:kept]).to eq([ { type: "meal", id: meal.id } ])
    end

    it "only changes volume when kcal is zero" do
      result = decide(action: "modify", volume_pct: 25)

      expect(result.counts).to include(meals: 0, nutrition_plans: 0, sessions: 2)
      expect(sets.reload.sets).to eq(5)
    end

    it "includes today + 7 and leaves today + 8 alone" do
      last = create(:meal, nutrition_plan: nutrition, day: 8, type: "snack", servings: 2.0)
      beyond = create(:meal, nutrition_plan: nutrition, day: 9, servings: 2.0)
      far = create(:session, training_plan: training, day: 9, duration_minutes: 40)

      decide

      expect([ last.reload.servings, beyond.reload.servings, far.reload.duration_minutes ]).to eq([ 1.8, 2.0, 40 ])
    end

    it "stacks repeated adjustments and undoes them one at a time" do
      original = values
      decide
      first = values
      decide(pending_review(link, week: 2))

      expect(meal.reload.servings).to eq(1.62)

      undo = -> { Calendar::UndoOperation.new(organization: link.organization, coach_client: link).call }
      undo.call
      expect(values).to eq(first)
      undo.call
      expect(values).to eq(original)
    end

    it "writes no operation when there is nothing in the next 7 days" do
      result = described_class.new(review: review, action: "apply", decided_by: nil, today: today + 30).call

      expect(result).to have_attributes(effect: :nothing_to_change, operation: nil)
      expect(CalendarOperation.count).to eq(0)
      expect(Adjustment.count).to eq(1)
    end

    it "discards without touching anything" do
      expect { expect(decide(action: "discard").effect).to eq(:discarded) }.not_to(change { values })
    end
  end
end
