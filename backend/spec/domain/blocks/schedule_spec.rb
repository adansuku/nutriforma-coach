# frozen_string_literal: true

require "rails_helper"

# NUTRI-046: expanding a block tree into its sessions (pure Ruby, no DB).
RSpec.describe Blocks::Schedule do
  def session(id)
    described_class::Node.new(id: id, kind: "training_session")
  end

  def composite(id, kind, slots)
    described_class::Node.new(id: id, kind: kind, slots: slots.map do |day_offset, position, child|
      described_class::Slot.new(day_offset: day_offset, position: position, child: child)
    end)
  end

  def week(id, slots)
    composite(id, "training_week", slots)
  end

  def program(id, slots)
    composite(id, "training_program", slots)
  end

  let(:strength) { session("strength") }
  let(:run) { session("run") }
  let(:long_run) { session("long_run") }
  let(:base_week) { week("week", [ [ 0, 0, strength ], [ 2, 0, run ], [ 4, 0, long_run ] ]) }

  it "schedules a session alone on day 0, one day long" do
    schedule = described_class.new(strength)

    expect(schedule.entries).to eq([ { day_offset: 0, session_block_id: "strength", position: 0 } ])
    expect(schedule.length_days).to eq(1)
    expect(schedule.depth).to eq(1)
  end

  it "schedules a week's sessions on their days, seven days long" do
    schedule = described_class.new(base_week)

    expect(schedule.entries.map { |e| [ e[:day_offset], e[:session_block_id] ] })
      .to eq([ [ 0, "strength" ], [ 2, "run" ], [ 4, "long_run" ] ])
    expect(schedule.length_days).to eq(7)
    expect(schedule.depth).to eq(2)
  end

  it "keeps an empty week seven days long and an empty program zero" do
    expect(described_class.new(week("w", [])).length_days).to eq(7)
    expect(described_class.new(program("p", [])).length_days).to eq(0)
    expect(described_class.new(program("p", [])).entries).to eq([])
  end

  it "expands a 4-week program built from 3 sessions into 12 sessions over 28 days" do
    schedule = described_class.new(program("p", [ 0, 7, 14, 21 ].map { |offset| [ offset, 0, base_week ] }))

    expect(schedule.entries.size).to eq(12)
    expect(schedule.entries.map { |e| e[:day_offset] }).to eq([ 0, 2, 4, 7, 9, 11, 14, 16, 18, 21, 23, 25 ])
    expect(schedule.entries.map { |e| e[:position] }.uniq).to eq([ 0 ])
    expect(schedule.length_days).to eq(28)
    expect(schedule.depth).to eq(3)
  end

  it "orders the sessions of the same day by slot position, numbering them from 0" do
    schedule = described_class.new(week("w", [ [ 1, 1, run ], [ 1, 0, strength ], [ 0, 0, long_run ] ]))

    expect(schedule.entries).to eq([
      { day_offset: 0, session_block_id: "long_run", position: 0 },
      { day_offset: 1, session_block_id: "strength", position: 0 },
      { day_offset: 1, session_block_id: "run", position: 1 }
    ])
  end

  it "orders same-day sessions of two weeks on the same offset by the weeks' order" do
    second = week("w2", [ [ 0, 0, run ] ])
    schedule = described_class.new(program("p", [ [ 0, 1, second ], [ 0, 0, week("w1", [ [ 0, 0, strength ] ]) ] ]))

    expect(schedule.entries.map { |e| [ e[:session_block_id], e[:position] ] }).to eq([ [ "strength", 0 ], [ "run", 1 ] ])
  end

  it "nests programs: offsets add up and the length rounds up to whole weeks" do
    inner = program("inner", [ [ 0, 0, base_week ], [ 7, 0, base_week ] ])
    outer = program("outer", [ [ 0, 0, inner ], [ 14, 0, base_week ] ])
    schedule = described_class.new(outer)

    expect(schedule.entries.size).to eq(9)
    expect(schedule.entries.last).to eq(day_offset: 18, session_block_id: "long_run", position: 0)
    expect(schedule.length_days).to eq(21)
    expect(schedule.depth).to eq(4)
  end

  it "rounds a program's length up to a whole week" do
    # A program child that is itself an empty program ends at its offset.
    expect(described_class.new(program("p", [ [ 7, 0, program("empty", []) ] ])).length_days).to eq(7)
  end

  it "raises TooDeep beyond #{described_class::MAX_DEPTH} levels" do
    level4 = program("p3", [ [ 0, 0, program("p2", [ [ 0, 0, program("p1", [ [ 0, 0, base_week ] ]) ] ]) ] ])

    expect { described_class.new(level4).entries }.to raise_error(described_class::TooDeep)
    expect { described_class.new(level4).length_days }.to raise_error(described_class::TooDeep)
    expect { described_class.new(level4).depth }.to raise_error(described_class::TooDeep)
  end

  # NUTRI-047: only length_days applies to the nutrition kinds.
  it "makes a meal and a nutrition day one day long and a nutrition week seven" do
    meal = described_class::Node.new(id: "meal", kind: "meal")
    day = described_class::Node.new(id: "day", kind: "nutrition_day")
    nutrition_week = composite("nweek", "nutrition_week", [ [ 0, 0, day ], [ 3, 0, day ] ])

    expect(described_class.new(meal).length_days).to eq(1)
    expect(described_class.new(day).length_days).to eq(1)
    expect(described_class.new(nutrition_week).length_days).to eq(7)
    expect(described_class.new(composite("empty", "nutrition_week", [])).length_days).to eq(7)
  end

  # NUTRI-048: the leaves Calendar::ApplyBlock lays on dates.
  describe "#leaves" do
    let(:day_a) { described_class::Node.new(id: "day_a", kind: "nutrition_day") }
    let(:day_b) { described_class::Node.new(id: "day_b", kind: "nutrition_day") }

    it "expands a nutrition week into its days" do
      schedule = described_class.new(composite("nweek", "nutrition_week", [ [ 3, 0, day_b ], [ 0, 0, day_a ] ]))

      expect(schedule.leaves).to eq([
        { day_offset: 0, block_id: "day_a", kind: "nutrition_day", position: 0 },
        { day_offset: 3, block_id: "day_b", kind: "nutrition_day", position: 0 }
      ])
      expect(schedule.entries).to eq([])
    end

    it "makes a meal and a nutrition day their own single leaf" do
      meal = described_class::Node.new(id: "meal", kind: "meal")

      expect(described_class.new(meal).leaves).to eq([ { day_offset: 0, block_id: "meal", kind: "meal", position: 0 } ])
      expect(described_class.new(day_a).leaves.map { |leaf| leaf[:kind] }).to eq([ "nutrition_day" ])
    end

    it "lists the same training sessions as entries, with the generic keys" do
      schedule = described_class.new(base_week)

      expect(schedule.leaves.map { |leaf| [ leaf[:day_offset], leaf[:block_id], leaf[:kind], leaf[:position] ] })
        .to eq(schedule.entries.map { |e| [ e[:day_offset], e[:session_block_id], "training_session", e[:position] ] })
    end
  end
end
