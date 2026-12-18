# frozen_string_literal: true

require "rails_helper"

RSpec.describe Profile, type: :model do
  it "builds a valid profile" do
    expect(build(:profile)).to be_valid
  end

  describe "food_aversions (NUTRI-041)" do
    it "strips whitespace and keeps inner line breaks" do
      profile = create(:profile, food_aversions: "  no me gusta el hígado\ni el brócoli \n")

      expect(profile.reload.food_aversions).to eq("no me gusta el hígado\ni el brócoli")
    end

    it "normalizes blank to nil" do
      expect(create(:profile, food_aversions: "  \n ").reload.food_aversions).to be_nil
    end

    it "accepts 1000 characters and rejects 1001" do
      expect(build(:profile, food_aversions: "a" * 1000)).to be_valid

      profile = build(:profile, food_aversions: "a" * 1001)
      expect(profile).not_to be_valid
      expect(profile.errors.details[:food_aversions]).to include(a_hash_including(error: :too_long))
    end
  end

  describe "secondary_goal (NUTRI-042)" do
    it "strips whitespace and keeps inner line breaks" do
      profile = create(:profile, secondary_goal: "  correr un 10k\ny ganar fuerza \n")

      expect(profile.reload.secondary_goal).to eq("correr un 10k\ny ganar fuerza")
    end

    it "normalizes blank to nil" do
      expect(create(:profile, secondary_goal: "  \n ").reload.secondary_goal).to be_nil
    end

    it "accepts 1000 characters and rejects 1001" do
      expect(build(:profile, secondary_goal: "a" * 1000)).to be_valid

      profile = build(:profile, secondary_goal: "a" * 1001)
      expect(profile).not_to be_valid
      expect(profile.errors.details[:secondary_goal]).to include(a_hash_including(error: :too_long))
    end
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

RSpec.describe Profile, "meal_times (NUTRI-023)", type: :model do
  let(:profile) { create(:profile) }

  it "defaults to no overrides" do
    expect(profile.meal_times).to eq({})
  end

  it "resolves the full schedule from Meal::DEFAULT_TIMES when there are no overrides" do
    expect(profile.resolved_meal_times).to eq(Meal::DEFAULT_TIMES)
  end

  it "applies its overrides on top of the defaults" do
    profile.update!(meal_times: { "dinner" => "20:30" })

    expect(profile.resolved_meal_times).to eq(
      "breakfast" => "08:00", "lunch" => "14:00", "snack" => "17:30", "dinner" => "20:30"
    )
  end

  it "accepts the boundaries 00:00 and 23:59" do
    profile.meal_times = { "breakfast" => "00:00", "dinner" => "23:59" }

    expect(profile).to be_valid
  end

  it "rejects a meal type that does not exist" do
    profile.meal_times = { "brunch" => "10:00" }

    expect(profile).not_to be_valid
    expect(profile.errors.details[:meal_times]).to include(a_hash_including(error: :unknown_values, value: "brunch"))
  end

  [ "25:00", "12:60", "8:00", "08:00:00", "", 800, nil ].each do |time|
    it "rejects #{time.inspect} as a time" do
      profile.meal_times = { "dinner" => time }

      expect(profile).not_to be_valid
      expect(profile.errors.details[:meal_times]).to include(a_hash_including(error: :invalid_time))
    end
  end

  it "rejects a non-object value" do
    profile.meal_times = [ "08:00" ]

    expect(profile).not_to be_valid
    expect(profile.errors.details[:meal_times]).to include(a_hash_including(error: :invalid))
  end

  it "does not block unrelated updates when the stored schedule is untouched" do
    profile.update_column(:meal_times, { "dinner" => "late" })

    expect(profile.reload.update(weight: 80)).to be(true)
  end

  describe "#merge_meal_times" do
    it "keeps the other overrides and drops a nil one" do
      profile.update!(meal_times: { "breakfast" => "07:30", "lunch" => "13:30" })

      profile.merge_meal_times("dinner" => "20:30", lunch: nil)

      expect(profile.meal_times).to eq("breakfast" => "07:30", "dinner" => "20:30")
    end
  end
end
