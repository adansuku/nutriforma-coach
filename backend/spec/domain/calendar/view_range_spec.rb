# frozen_string_literal: true

require "rails_helper"

# NUTRI-053: the dates a calendar page of the coach panel shows.
RSpec.describe Calendar::ViewRange do
  def range(view, date)
    described_class.new(view: view, date: Date.iso8601(date))
  end

  describe "week" do
    it "is the ISO week (Monday to Sunday) containing the date" do
      week = range("week", "2026-12-17")

      expect([ week.from, week.to ]).to eq([ Date.new(2026, 12, 14), Date.new(2026, 12, 20) ])
      expect(week.weeks).to eq([ (Date.new(2026, 12, 14)..Date.new(2026, 12, 20)).to_a ])
      expect(week).not_to be_month
    end

    it "keeps a Monday and a Sunday in their own week" do
      expect(range("week", "2026-12-14").from).to eq(Date.new(2026, 12, 14))
      expect(range("week", "2026-12-20").from).to eq(Date.new(2026, 12, 14))
    end

    it "crosses the year and moves by 7 days" do
      week = range("week", "2027-01-01")

      expect([ week.from, week.to ]).to eq([ Date.new(2026, 12, 28), Date.new(2027, 1, 3) ])
      expect([ week.previous_date, week.next_date ]).to eq([ Date.new(2026, 12, 21), Date.new(2027, 1, 4) ])
      expect(week.in_month?(Date.new(2026, 12, 28))).to be(true)
    end
  end

  describe "month" do
    it "covers the month with whole ISO weeks" do
      month = range("month", "2026-12-17")

      expect([ month.from, month.to ]).to eq([ Date.new(2026, 11, 30), Date.new(2027, 1, 3) ])
      expect(month.weeks.size).to eq(5)
      expect(month.weeks).to all(have_attributes(size: 7))
      expect(month.in_month?(Date.new(2026, 11, 30))).to be(false)
      expect(month.in_month?(Date.new(2026, 12, 31))).to be(true)
    end

    it "never shows more than 42 days (6 weeks)" do
      month = range("month", "2027-05-10") # May 2027 starts on a Saturday, 31 days

      expect((month.to - month.from).to_i + 1).to eq(42)
    end

    it "shows 4 weeks for a February that starts on a Monday" do
      month = range("month", "2027-02-20")

      expect([ month.from, month.to ]).to eq([ Date.new(2027, 2, 1), Date.new(2027, 2, 28) ])
    end

    it "moves to the first day of the previous / next month, across the year" do
      month = range("month", "2026-12-31")

      expect([ month.previous_date, month.next_date ]).to eq([ Date.new(2026, 11, 1), Date.new(2027, 1, 1) ])
    end
  end

  it "falls back to the week for an unknown view" do
    expect(range("year", "2026-12-17").view).to eq("week")
    expect(described_class.view(nil)).to eq("week")
    expect(described_class.view("month")).to eq("month")
  end
end
