# frozen_string_literal: true

require "rails_helper"

RSpec.describe BuildAthlete do
  def weekly_kcal(sport)
    described_class.new(build(:profile, sport: sport)).call.weekly_exercise_kcal
  end

  it "uses each running sport's own MET" do
    expect(weekly_kcal("trail")).not_to eq(weekly_kcal("strength"))
    expect(weekly_kcal("road")).not_to eq(weekly_kcal("strength"))
  end

  it "gives gym the strength MET (NUTRI-115)" do
    expect(weekly_kcal("gym")).to eq(weekly_kcal("strength"))
  end

  # PROVISIONAL (NUTRI-049): no per-sport MET yet for the new sports.
  it "falls back to the strength MET for sports without their own MET" do
    expect(weekly_kcal("boxing")).to eq(weekly_kcal("strength"))
    expect(weekly_kcal("padel")).to eq(weekly_kcal("strength"))
  end
end
