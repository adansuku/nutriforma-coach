# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssignPhases do
  let(:goal) { create(:goal, event_type: "10k", target_date: Date.current + 12.weeks) }

  describe "#call" do
    it "persists the 4 computed phases on the goal" do
      described_class.new(goal).call

      expect(goal.phases.order(:starts_on).pluck(:phase_type)).to eq(%w[base build peak taper])
    end

    it "returns the goal and a viability result" do
      _goal, viability = described_class.new(goal).call

      expect(viability).to be_ok
    end

    it "returns a warning viability result without blocking persistence" do
      short_goal = create(:goal, event_type: "marathon", target_date: Date.current + 3.weeks)

      _goal, viability = described_class.new(short_goal).call

      expect(viability.status).to eq("warning")
      expect(short_goal.phases.count).to be > 0
    end

    it "replaces existing phases when called again (idempotent re-assignment)" do
      described_class.new(goal).call
      expect { described_class.new(goal).call }.not_to change { goal.phases.count }
    end

    it "rolls back if persisting a phase fails" do
      allow(Rules::PhaseAssigner).to receive(:call).and_return([ { phase_type: "invalid_type" } ])

      expect { described_class.new(goal).call }.to raise_error(ActiveRecord::RecordInvalid)
      expect(goal.phases.count).to eq(0)
    end
  end
end
