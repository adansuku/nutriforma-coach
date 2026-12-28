# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: which 7-day plan window a date goes to (pure Ruby, no DB).
RSpec.describe Calendar::WeekGrid do
  def grid(starts_ons, fallback = [])
    described_class.new(starts_ons: starts_ons, fallback_starts_ons: fallback)
  end

  let(:wednesday) { Date.new(2027, 1, 6) }

  it "puts a date in the existing window that covers it, first and last day included" do
    expect(grid([ wednesday ]).window_start(wednesday)).to eq(wednesday)
    expect(grid([ wednesday ]).window_start(wednesday + 6)).to eq(wednesday)
  end

  it "picks the latest window when two overlap" do
    expect(grid([ Date.new(2027, 1, 4), wednesday ]).window_start(Date.new(2027, 1, 8))).to eq(wednesday)
  end

  it "keeps the 7-day grid of the latest window for dates after it" do
    expect(grid([ wednesday ]).window_start(wednesday + 7)).to eq(wednesday + 7)
    expect(grid([ wednesday ]).window_start(wednesday + 20)).to eq(wednesday + 14)
  end

  it "keeps the grid for dates before the anchor too" do
    expect(grid([ wednesday ]).window_start(wednesday - 1)).to eq(wednesday - 7)
    expect(grid([ wednesday ]).window_start(wednesday - 7)).to eq(wednesday - 7)
    expect(grid([ wednesday ]).window_start(wednesday - 8)).to eq(wednesday - 14)
  end

  it "anchors on the latest window, not an older one off the grid" do
    older_monday = Date.new(2026, 12, 21)

    expect(grid([ older_monday, wednesday ]).window_start(wednesday + 9)).to eq(wednesday + 7)
  end

  it "falls back to the other type's latest window" do
    expect(grid([], [ Date.new(2026, 12, 30), wednesday ]).window_start(Date.new(2027, 1, 15))).to eq(wednesday + 7)
  end

  it "prefers its own type's grid over the other type's" do
    friday = Date.new(2027, 1, 8)

    expect(grid([ friday ], [ wednesday ]).window_start(friday + 7)).to eq(friday + 7)
  end

  it "uses the ISO Monday of the date when the client has no plans" do
    expect(grid([]).window_start(Date.new(2027, 1, 10))).to eq(Date.new(2027, 1, 4)) # a Sunday
    expect(grid([]).window_start(Date.new(2027, 1, 4))).to eq(Date.new(2027, 1, 4))
  end

  it "ignores plans without a start date" do
    expect(grid([ nil ], [ nil ]).window_start(wednesday)).to eq(Date.new(2027, 1, 4))
    expect(grid([ nil ]).covering(wednesday)).to be_nil
  end
end
