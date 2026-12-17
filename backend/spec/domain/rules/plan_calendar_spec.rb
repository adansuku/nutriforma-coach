# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::PlanCalendar do
  # Monday 2026-12-14 → Sunday 2026-12-20.
  let(:monday) { Date.new(2026, 12, 14) }

  def calendar(today)
    described_class.new(starts_on: monday, today: today)
  end

  describe "#date_for" do
    it "maps day N to starts_on + (N - 1)" do
      expect(calendar(monday).date_for(1)).to eq(monday)
      expect(calendar(monday).date_for(3)).to eq(Date.new(2026, 12, 16))
      expect(calendar(monday).date_for(7)).to eq(Date.new(2026, 12, 20))
    end

    it "returns nil for a day-less row" do
      expect(calendar(monday).date_for(nil)).to be_nil
    end
  end

  describe "#ends_on" do
    it "is the seventh day of the plan" do
      expect(calendar(monday).ends_on).to eq(Date.new(2026, 12, 20))
    end
  end

  describe "#period and #today_day" do
    it "is current with today_day 3 on the Wednesday of a Monday plan" do
      cal = calendar(Date.new(2026, 12, 16))

      expect(cal.period).to eq("current")
      expect(cal.today_day).to eq(3)
    end

    it "is current with today_day 1 on starts_on" do
      expect(calendar(monday).today_day).to eq(1)
    end

    it "is current with today_day 7 on ends_on" do
      cal = calendar(Date.new(2026, 12, 20))

      expect(cal.period).to eq("current")
      expect(cal.today_day).to eq(7)
    end

    it "is upcoming with no today_day the day before starts_on" do
      cal = calendar(monday - 1)

      expect(cal.period).to eq("upcoming")
      expect(cal.today_day).to be_nil
    end

    it "is finished with no today_day the day after ends_on" do
      cal = calendar(Date.new(2026, 12, 21))

      expect(cal.period).to eq("finished")
      expect(cal.today_day).to be_nil
    end

    it "does not wrap around for an old plan (no % 7)" do
      cal = calendar(monday + 9)

      expect(cal.period).to eq("finished")
      expect(cal.today_day).to be_nil
    end
  end

  describe "#days" do
    it "lists the 7 days with their dates" do
      days = calendar(monday).days

      expect(days.size).to eq(7)
      expect(days.first).to eq(day: 1, date: monday)
      expect(days.last).to eq(day: 7, date: Date.new(2026, 12, 20))
    end
  end

  describe "#training_days" do
    it "marks days without a session as explicit rest" do
      days = calendar(monday).training_days({ 1 => "s1", 3 => "s3" })

      expect(days.size).to eq(7)
      expect(days[0]).to eq(day: 1, date: monday, rest: false, session_id: "s1")
      expect(days[1]).to eq(day: 2, date: monday + 1, rest: true, session_id: nil)
      expect(days[2]).to include(rest: false, session_id: "s3")
      expect(days[3..].map { |d| d[:rest] }).to all(be(true))
    end
  end
end
