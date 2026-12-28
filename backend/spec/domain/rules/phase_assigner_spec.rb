# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::PhaseAssigner do
  def goal_double(event_type:, target_date:)
    instance_double(Goal, event_type: event_type, target_date: target_date)
  end

  describe ".call" do
    it "returns the 4 phases in chronological order" do
      goal = goal_double(event_type: "10k", target_date: Date.current + 12.weeks)
      phases = described_class.call(goal)

      expect(phases.map { |p| p[:phase_type] }).to eq(%w[base build peak taper])
    end

    it "ends the taper phase exactly on target_date" do
      target = Date.current + 12.weeks
      goal = goal_double(event_type: "10k", target_date: target)
      phases = described_class.call(goal)

      expect(phases.last[:ends_on]).to eq(target)
    end

    it "has no gaps or overlaps between consecutive phases" do
      goal = goal_double(event_type: "marathon", target_date: Date.current + 18.weeks)
      phases = described_class.call(goal)

      phases.each_cons(2) do |earlier, later|
        expect(later[:starts_on]).to eq(earlier[:ends_on] + 1)
      end
    end

    it "starts the base phase no earlier than today" do
      goal = goal_double(event_type: "10k", target_date: Date.current + 12.weeks)
      phases = described_class.call(goal)

      expect(phases.first[:starts_on]).to be >= Date.current
    end

    it "covers from today to target_date whatever the weekday of the deadline" do
      (1..30).each do |days|
        phases = described_class.call(goal_double(event_type: "10k", target_date: Date.current + days))

        expect(phases.first[:starts_on]).to eq(Date.current), "gap or overrun with #{days} days left"
        expect(phases).to all(satisfy { |p| p[:starts_on] <= p[:ends_on] })
      end
    end

    it "compresses by dropping the earliest phases when the deadline is very short, never extending past today" do
      goal = goal_double(event_type: "10k", target_date: Date.current + 3.weeks)
      phases = described_class.call(goal)

      expect(phases.first[:starts_on]).to be >= Date.current
      expect(phases.last[:ends_on]).to eq(goal.target_date)
      expect(phases.map { |p| p[:phase_type] }).to eq(%w[build peak taper])
    end

    it "falls back to a generic split for an uncatalogued event_type" do
      goal = goal_double(event_type: "hyrox", target_date: Date.current + 10.weeks)
      expect { described_class.call(goal) }.not_to raise_error
    end

    it "sets taper's volume_multiplier below 1.0" do
      goal = goal_double(event_type: "10k", target_date: Date.current + 12.weeks)
      phases = described_class.call(goal)
      taper = phases.find { |p| p[:phase_type] == "taper" }

      expect(taper[:volume_multiplier]).to be < 1.0
    end
  end
end
