# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::Compliance do
  # Wednesday; its ISO week starts on Monday 2026-12-14.
  let(:today) { Date.new(2026, 12, 16) }
  let(:monday) { Date.new(2026, 12, 14) }

  def train(date, planned: 1, done: 0)
    { date: date, sessions_planned: planned, sessions_done: done, meals_planned: 0, meals_done: 0 }
  end

  def eat(date, planned: 3, done: 0)
    { date: date, sessions_planned: 0, sessions_done: 0, meals_planned: planned, meals_done: done }
  end

  def result(facts) = described_class.new(facts: facts, today: today).call

  def statuses(facts) = result(facts)[:week].map { |d| d[:status] }

  describe "day status" do
    it "is fulfilled when all sessions of a training day are done" do
      expect(statuses([ train(monday, planned: 2, done: 2) ]).first).to eq(:fulfilled)
    end

    it "is missed when a past training day is partly done" do
      expect(statuses([ train(monday, planned: 2, done: 1) ]).first).to eq(:missed)
    end

    it "ignores meals on a training day" do
      fact = train(monday, done: 1).merge(meals_planned: 3, meals_done: 0)
      expect(statuses([ fact ]).first).to eq(:fulfilled)
    end

    it "treats a day with only meals as fulfilled with 2 of them done" do
      expect(statuses([ eat(monday, planned: 4, done: 2) ]).first).to eq(:fulfilled)
      expect(statuses([ eat(monday, planned: 4, done: 1) ]).first).to eq(:missed)
    end

    it "needs all meals when fewer than 2 are planned" do
      expect(statuses([ eat(monday, planned: 1, done: 1) ]).first).to eq(:fulfilled)
      expect(statuses([ eat(monday, planned: 1, done: 0) ]).first).to eq(:missed)
    end

    it "is none without plan (rest days with no meals included)" do
      expect(statuses([]).first).to eq(:none)
      expect(statuses([ train(monday, planned: 0) ]).first).to eq(:none)
    end

    it "is pending today when not yet fulfilled and fulfilled once done" do
      expect(statuses([ train(today) ])[2]).to eq(:pending)
      expect(statuses([ train(today, done: 1) ])[2]).to eq(:fulfilled)
    end

    it "is future after today, even when planned" do
      expect(statuses([ train(today + 1) ])[3]).to eq(:future)
    end

    it "ignores unplanned completions (more done than planned still fulfills)" do
      expect(statuses([ train(monday, planned: 1, done: 3) ]).first).to eq(:fulfilled)
    end
  end

  describe "week" do
    it "lists the current Monday to Sunday" do
      week = result([])[:week]
      expect(week.map { |d| d[:date] }).to eq((monday..monday + 6).to_a)
    end

    it "starts the week on Monday when today is Sunday" do
      sunday = Date.new(2026, 12, 20)
      week = described_class.new(facts: [], today: sunday).call[:week]
      expect(week.first[:date]).to eq(monday)
      expect(week.last[:date]).to eq(sunday)
    end
  end

  describe "streak" do
    it "counts consecutive fulfilled days ending today" do
      facts = [ train(today - 2, done: 1), train(today - 1, done: 1), train(today, done: 1) ]
      expect(result(facts)[:streak]).to eq(3)
    end

    it "ends yesterday while today is pending, without breaking" do
      facts = [ train(today - 2, done: 1), train(today - 1, done: 1), train(today) ]
      expect(result(facts)[:streak]).to eq(2)
    end

    it "is stopped by a missed day" do
      facts = [ train(today - 3, done: 1), train(today - 2), train(today - 1, done: 1) ]
      expect(result(facts)[:streak]).to eq(1)
    end

    it "treats none days as transparent" do
      facts = [ train(today - 3, done: 1), train(today - 1, done: 1), train(today, done: 1) ]
      expect(result(facts)[:streak]).to eq(3)
    end

    it "mixes training and nutrition days" do
      facts = [ eat(today - 2, done: 2), train(today - 1, done: 1) ]
      expect(result(facts)[:streak]).to eq(2)
    end

    it "resets to 0 after a miss yesterday" do
      expect(result([ train(today - 2, done: 1), train(today - 1) ])[:streak]).to eq(0)
    end

    it "is 0 without data" do
      expect(result([])[:streak]).to eq(0)
    end

    it "keeps growing past the 8-week window, also when it slides on Monday" do
      facts = (0..69).map { |n| train(monday - n, done: 1) }
      expect(described_class.new(facts: facts.drop(1), today: monday - 1).call[:streak]).to eq(69)
      expect(described_class.new(facts: facts, today: monday).call[:streak]).to eq(70)
    end

    it "is capped at STREAK_DAYS" do
      facts = (0..described_class::STREAK_DAYS + 10).map { |n| train(today - n, done: 1) }
      expect(result(facts)[:streak]).to eq(described_class::STREAK_DAYS)
    end
  end

  describe "#streak_beyond_window?" do
    def beyond?(facts) = described_class.new(facts: facts, today: today).streak_beyond_window?

    it "is true without a missed day in the window (today pending included)" do
      expect(beyond?([ train(monday, done: 1), train(today) ])).to be(true)
    end

    it "is false with a missed day in the window" do
      expect(beyond?([ train(monday) ])).to be(false)
    end
  end

  describe "weeks" do
    it "returns 8 weeks, oldest first, ending in the current one" do
      weeks = result([])[:weeks]
      starts = weeks.map { |w| w[:week_start] }
      expect(starts.size).to eq(8)
      expect(starts.last).to eq(monday)
      expect(starts).to eq(starts.sort)
      expect(starts.each_cons(2).map { |a, b| b - a }.uniq).to eq([ 7 ])
    end

    it "has nil percent when there are no planned days" do
      week = result([])[:weeks].last
      expect(week).to include(planned_days: 0, fulfilled_days: 0, percent: nil)
    end

    it "computes the percent over planned days up to today (partial week)" do
      facts = [ train(monday, done: 1), train(monday + 1), train(today, done: 1), train(today + 2) ]
      expect(result(facts)[:weeks].last).to include(planned_days: 3, fulfilled_days: 2, percent: 67)
    end

    it "does not count a pending today nor future days" do
      facts = [ train(monday, done: 1), train(today) ]
      expect(result(facts)[:weeks].last).to include(planned_days: 1, fulfilled_days: 1, percent: 100)
    end

    it "counts workouts planned for the whole week and done ones" do
      facts = [ train(monday, planned: 2, done: 2), train(today, done: 0), train(today + 3, planned: 1) ]
      expect(result(facts)[:weeks].last).to include(workouts_planned: 4, workouts_done: 2)
    end

    it "does not count meals as workouts" do
      expect(result([ eat(monday, done: 3) ])[:weeks].last).to include(workouts_planned: 0, workouts_done: 0)
    end

    it "sums workouts done over the 8 weeks" do
      facts = [ train(monday, done: 1), train(monday - 7, done: 1), train(monday - 14, planned: 2, done: 1) ]
      expect(result(facts)[:workouts_done]).to eq(3)
    end

    it "ignores facts outside the window" do
      facts = [ train(monday - 8 * 7, done: 1) ]
      expect(result(facts)).to include(workouts_done: 0, has_data: false)
    end
  end

  describe "has_data" do
    it "is false without planned days" do
      expect(result([ train(monday, planned: 0) ])[:has_data]).to be(false)
    end

    it "is true with any planned day in the window" do
      expect(result([ eat(monday - 20) ])[:has_data]).to be(true)
    end
  end
end
