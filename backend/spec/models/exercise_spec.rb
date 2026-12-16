# frozen_string_literal: true

require "rails_helper"

RSpec.describe Exercise, type: :model do
  it "builds a valid exercise" do
    expect(build(:exercise)).to be_valid
  end

  it "accepts any sport of the catalog, including new ones" do
    expect(build(:exercise, sport: "boxing")).to be_valid
    expect(build(:exercise, sport: "padel")).to be_valid
  end

  it "allows no sport" do
    expect(build(:exercise, sport: nil)).to be_valid
  end

  it "rejects an unknown sport" do
    exercise = build(:exercise, sport: "quidditch")
    expect(exercise).not_to be_valid
    expect(exercise.errors[:sport]).to be_present
  end

  it "rejects a deactivated sport on a new value" do
    Sport.find_by!(key: "padel").update!(active: false)
    expect(build(:exercise, sport: "padel")).not_to be_valid
  end

  it "does not block unrelated updates when its sport was deactivated later" do
    exercise = create(:exercise, sport: "padel")
    Sport.find_by!(key: "padel").update!(active: false)
    expect(exercise.update(name: "Renamed")).to be true
  end

  it "accepts the technique type" do
    expect(build(:exercise, type: "technique")).to be_valid
  end

  it "defaults metrics to an empty array" do
    expect(create(:exercise).metrics).to eq([])
  end

  describe "metrics" do
    it "accepts metrics of its sport" do
      expect(build(:exercise, sport: "boxing", metrics: %w[rounds work_seconds rest_seconds])).to be_valid
    end

    it "rejects a metric outside its sport" do
      exercise = build(:exercise, sport: "boxing", metrics: %w[rounds power_watts])
      expect(exercise).not_to be_valid
      expect(exercise.errors[:metrics].join).to include("power_watts")
    end

    it "accepts any known metric when there is no sport" do
      expect(build(:exercise, sport: nil, metrics: %w[power_watts rounds])).to be_valid
    end

    it "rejects an unknown metric when there is no sport" do
      expect(build(:exercise, sport: nil, metrics: %w[punches])).not_to be_valid
    end

    it "re-validates the metrics when the sport changes" do
      exercise = create(:exercise, sport: "boxing", metrics: %w[rounds])
      expect(exercise.update(sport: "cycling")).to be false
      expect(exercise.errors[:metrics]).to be_present
    end

    it "re-validates the metrics when only the metrics change" do
      exercise = create(:exercise, sport: "boxing", metrics: %w[rounds])
      expect(exercise.update(metrics: %w[rounds power_watts])).to be false
      expect(exercise.errors[:metrics].join).to include("power_watts")
    end

    # config/sports.yml may later drop a metric from a sport: existing rows
    # keep it and must not block an unrelated edit (e.g. a rename).
    it "does not re-validate untouched metrics on unrelated updates" do
      exercise = create(:exercise, sport: "boxing", metrics: %w[rounds rpe])
      Sport.find_by!(key: "boxing").update!(metrics: %w[rounds])

      expect(exercise.reload.update(name: "Renamed")).to be true
    end
  end
end
