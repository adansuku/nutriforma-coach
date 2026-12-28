# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: origin/source block on plans, sessions and meals, and the new
# columns a block brings into a plan.
RSpec.describe "Plan planner columns", type: :model do
  %i[training_plan nutrition_plan session meal].each do |factory_name|
    it "defaults #{factory_name} origin to engine and rejects an unknown origin" do
      record = create(factory_name)

      expect(record.origin).to eq("engine")
      expect(build(factory_name, origin: "robot")).not_to be_valid
      expect(build(factory_name, origin: "coach")).to be_valid
    end
  end

  it "nulls the source block of plans, sessions and meals when the block is deleted" do
    block = create(:block)
    session = create(:session, origin: "coach", source_block: block)
    meal = create(:meal, origin: "coach", source_block: block)
    plan = create(:training_plan, origin: "coach", source_block: block)

    block.destroy!

    expect([ session, meal, plan ].map { |record| record.reload.source_block_id }).to eq([ nil, nil, nil ])
  end

  describe Session do
    it "accepts the engine types and every sport session type" do
      (Session::TYPES + Sport::SESSION_TYPES).each do |type|
        expect(build(:session, type: type)).to be_valid
      end
      expect(build(:session, type: "nap")).not_to be_valid
      expect(build(:session, type: nil)).to be_valid
    end

    it "orders a plan's sessions by day, then position" do
      plan = create(:training_plan)
      second = create(:session, training_plan: plan, day: 1, position: 1)
      third = create(:session, training_plan: plan, day: 2, position: 0)
      first = create(:session, training_plan: plan, day: 1, position: 0)

      expect(plan.reload.sessions.to_a).to eq([ first, second, third ])
    end

    it "validates name and position" do
      expect(build(:session, name: "x" * 121)).not_to be_valid
      expect(build(:session, position: -1)).not_to be_valid
    end

    it "nulls its calendar operation when the log row is deleted" do
      operation = CalendarOperation.create!(organization: create(:organization), client: create(:user), kind: "apply")
      session = create(:session, calendar_operation: operation)

      operation.delete

      expect(session.reload.calendar_operation_id).to be_nil
    end
  end

  describe SessionExercise do
    it "defaults metrics to an empty object and stringifies its keys" do
      expect(create(:session_exercise).metrics).to eq({})
      expect(build(:session_exercise, metrics: { rpe: 8 }).metrics).to eq("rpe" => 8)
    end

    it "validates the prescription columns" do
      expect(build(:session_exercise, duration_seconds: 60, distance_m: 400, rounds: 3, intensity: "Z2")).to be_valid
      expect(build(:session_exercise, rounds: -1)).not_to be_valid
      expect(build(:session_exercise, metrics: [ 1 ])).not_to be_valid
    end
  end

  describe Meal do
    it "accepts an HH:MM time or none, and rejects anything else" do
      expect(build(:meal, time: "08:30")).to be_valid
      expect(build(:meal, time: " ")).to be_valid
      expect(build(:meal, time: "8:30")).not_to be_valid
      expect(build(:meal, time: "24:00")).not_to be_valid
    end

    it "orders a plan's meals by day, then position" do
      plan = create(:nutrition_plan)
      second = create(:meal, nutrition_plan: plan, day: 1, position: 1)
      third = create(:meal, nutrition_plan: plan, day: 2, position: 0)
      first = create(:meal, nutrition_plan: plan, day: 1, position: 0)

      expect(plan.reload.meals.to_a).to eq([ first, second, third ])
    end
  end
end
