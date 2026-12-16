# frozen_string_literal: true

require "rails_helper"

RSpec.describe Profile, type: :model do
  it "builds a valid profile" do
    expect(build(:profile)).to be_valid
  end

  it "accepts several diet_prefs at once (e.g. vegan and gluten_free)" do
    expect(build(:profile, diet_prefs: %w[vegan gluten_free])).to be_valid
  end

  it "accepts several allergies at once" do
    expect(build(:profile, allergies: %w[lactosa frutos_secos])).to be_valid
  end

  it "rejects an unknown diet_prefs value" do
    profile = build(:profile, diet_prefs: [ "paleo" ])
    expect(profile).not_to be_valid
    expect(profile.errors[:diet_prefs]).to be_present
  end

  it "rejects an unknown allergies value" do
    profile = build(:profile, allergies: [ "polen" ])
    expect(profile).not_to be_valid
    expect(profile.errors[:allergies]).to be_present
  end

  it "defaults diet_prefs and allergies to an empty array" do
    profile = create(:profile)
    expect(profile.diet_prefs).to eq([])
    expect(profile.allergies).to eq([])
  end

  it "does not block unrelated updates on a row still holding legacy free text" do
    profile = create(:profile)
    profile.update_columns(diet_prefs: [ "Vegetariano" ], allergies: [ "frutos secos" ])
    expect(profile.reload.update(weight: 70)).to be true
  end
end

RSpec.describe Profile, "sport (NUTRI-049)", type: :model do
  it "accepts a catalog sport the engine doesn't plan (a coach's client)" do
    expect(build(:profile, sport: "boxing")).to be_valid
  end

  it "keeps the existing trail/road/strength values valid" do
    %w[trail road strength].each { |sport| expect(build(:profile, sport: sport)).to be_valid }
  end

  it "allows no sport" do
    expect(build(:profile, sport: nil)).to be_valid
  end

  it "rejects an unknown sport" do
    profile = build(:profile, sport: "quidditch")
    expect(profile).not_to be_valid
    expect(profile.errors[:sport]).to be_present
  end

  it "exposes the sport's i18n name" do
    expect(build(:profile, sport: "road").sport_name).to eq("Running")
  end

  it "rejects a deactivated sport as a new value" do
    Sport.find_by!(key: "padel").update!(active: false)

    profile = build(:profile, sport: "padel")
    expect(profile).not_to be_valid
    expect(profile.errors[:sport]).to be_present
  end

  # The athlete keeps editing weight/days while the coach's sport is retired.
  it "does not block unrelated updates when its sport was deactivated later" do
    profile = create(:profile, sport: "padel")
    Sport.find_by!(key: "padel").update!(active: false)

    expect(profile.reload.update(weight: 70)).to be true
  end
end
