# frozen_string_literal: true

require "rails_helper"

RSpec.describe BlockExercise, type: :model do
  let(:trail_session) { create(:block, sport: "trail") }

  it "builds a valid row" do
    expect(build(:block_exercise)).to be_valid
  end

  it "only belongs to session blocks" do
    row = build(:block_exercise, block: create(:block, :week))

    expect(row).not_to be_valid
    expect(row.errors.details[:block]).to include(error: :not_a_session)
  end

  it "requires non-negative integers in the count columns" do
    BlockExercise::COUNT_COLUMNS.each do |column|
      expect(build(:block_exercise, column => -1)).not_to be_valid
      expect(build(:block_exercise, column => 1.5)).not_to be_valid
      expect(build(:block_exercise, column => 0)).to be_valid
    end
  end

  it "accepts free text in reps and intensity, with a length limit" do
    expect(build(:block_exercise, reps: "AMRAP", intensity: "70% 1RM")).to be_valid
    expect(build(:block_exercise, reps: "x" * 31)).not_to be_valid
  end

  describe "metrics" do
    it "accepts metrics of the block's sport with numeric values" do
      row = build(:block_exercise, block: trail_session, metrics: { elevation_gain_m: 400, rpe: 7.5 })

      expect(row).to be_valid
      expect(row.metrics).to eq("elevation_gain_m" => 400, "rpe" => 7.5)
    end

    it "rejects a metric outside the block's sport (rounds in a trail block)" do
      row = build(:block_exercise, block: trail_session, metrics: { "rounds" => 3 })

      expect(row).not_to be_valid
      expect(row.errors[:metrics].join).to include("rounds")
    end

    it "accepts any known metric when the block has no sport" do
      expect(build(:block_exercise, block: create(:block, sport: nil), metrics: { "power_watts" => 250 })).to be_valid
      expect(build(:block_exercise, block: create(:block, sport: nil), metrics: { "punches" => 3 })).not_to be_valid
    end

    it "accepts a short text only for pace and heart_rate_zone" do
      expect(build(:block_exercise, block: trail_session, metrics: { "pace" => "4:30/km", "heart_rate_zone" => "Z2" }))
        .to be_valid
      expect(build(:block_exercise, block: trail_session, metrics: { "pace" => "x" * 21 })).not_to be_valid
      expect(build(:block_exercise, block: trail_session, metrics: { "rpe" => "hard" })).not_to be_valid
    end

    it "rejects negative numbers, booleans and non-hash values" do
      expect(build(:block_exercise, block: trail_session, metrics: { "rpe" => -1 })).not_to be_valid
      expect(build(:block_exercise, block: trail_session, metrics: { "rpe" => true })).not_to be_valid
      row = build(:block_exercise, block: trail_session, metrics: [ "rpe" ])
      expect(row).not_to be_valid
      expect(row.errors.details[:metrics]).to include(error: :invalid)
    end
  end
end
