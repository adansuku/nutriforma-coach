# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::ViabilityCheck do
  def goal_double(event_type:, target_date:)
    instance_double(Goal, event_type: event_type, target_date: target_date)
  end

  describe ".call" do
    it "returns ok when there's enough time for the event_type" do
      goal = goal_double(event_type: "10k", target_date: Date.current + 12.weeks)
      result = described_class.call(goal)

      expect(result).to be_ok
      expect(result.message_key).to be_nil
    end

    it "returns a warning when the deadline is below the minimum weeks" do
      goal = goal_double(event_type: "marathon", target_date: Date.current + 3.weeks)
      result = described_class.call(goal)

      expect(result.status).to eq("warning")
      expect(result.message_key).to be_present
      expect(result.weeks_available).to be < result.min_weeks_required
    end

    it "uses the fallback minimum for an uncatalogued event_type" do
      goal = goal_double(event_type: "hyrox", target_date: Date.current + 12.weeks)
      expect { described_class.call(goal) }.not_to raise_error
    end
  end
end
