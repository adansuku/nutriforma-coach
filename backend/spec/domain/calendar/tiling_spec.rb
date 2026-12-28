# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: laying a block's entries on real dates (pure Ruby, no DB).
RSpec.describe Calendar::Tiling do
  let(:monday) { Date.new(2027, 1, 4) }
  let(:week_entries) { [ { day_offset: 0, block_id: "a" }, { day_offset: 2, block_id: "b" }, { day_offset: 4, block_id: "c" } ] }

  def tiling(**options)
    described_class.new(entries: week_entries, length_days: 7, starts_on: monday, **options)
  end

  it "lays the block once from starts_on without until" do
    result = tiling.dated_entries

    expect(result.map { |e| [ e[:block_id], e[:date], e[:repetition] ] })
      .to eq([ [ "a", monday, 0 ], [ "b", monday + 2, 0 ], [ "c", monday + 4, 0 ] ])
    expect(tiling.ends_on).to eq(monday + 6)
  end

  it "repeats every length_days up to until (inclusive) and cuts entries after it" do
    result = tiling(until_on: monday + 16).dated_entries

    expect(result.map { |e| e[:date] }).to eq([ monday, monday + 2, monday + 4, monday + 7, monday + 9, monday + 11,
                                                monday + 14, monday + 16 ])
    expect(result.last[:repetition]).to eq(2)
    expect(tiling(until_on: monday + 16).ends_on).to eq(monday + 16)
  end

  it "includes an entry that falls exactly on until" do
    expect(tiling(until_on: monday + 2).dated_entries.map { |e| e[:block_id] }).to eq(%w[a b])
  end

  it "repeats a one-day block every day and filters by ISO weekdays" do
    session = described_class.new(entries: [ { day_offset: 0, block_id: "s" } ], length_days: 1,
                                  starts_on: monday, until_on: monday + 13, weekdays: [ 1, 3, 5 ])

    expect(session.dated_entries.map { |e| e[:date].cwday }).to eq([ 1, 3, 5, 1, 3, 5 ])
  end

  it "filters a week block by weekdays" do
    expect(tiling(weekdays: [ 3, 7 ]).dated_entries.map { |e| e[:block_id] }).to eq([ "b" ])
  end

  it "lays nothing for an empty program" do
    empty = described_class.new(entries: [], length_days: 0, starts_on: monday, until_on: monday + 30)

    expect(empty.dated_entries).to eq([])
  end

  it "rejects until before starts_on" do
    expect { tiling(until_on: monday - 1) }
      .to raise_error(described_class::InvalidRange) { |error| expect(error.reason).to eq(:until_before_start) }
  end

  it "accepts a span of exactly 364 days and rejects 365" do
    expect(tiling(until_on: monday + 363).dated_entries.size).to eq(52 * 3)
    expect { tiling(until_on: monday + 364) }
      .to raise_error(described_class::InvalidRange) { |error| expect(error.reason).to eq(:span_too_long) }
  end

  it "rejects a program longer than the span limit even without until" do
    expect { described_class.new(entries: [], length_days: 371, starts_on: monday) }
      .to raise_error(described_class::InvalidRange)
  end

  it "keeps the extra keys of each entry" do
    expect(tiling.dated_entries.first).to include(day_offset: 0, block_id: "a")
  end
end
