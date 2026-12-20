# frozen_string_literal: true

require "rails_helper"

RSpec.describe SportCatalog do
  # The suite already synced config/sports.yml (spec/support/sport_catalog.rb).
  it "loads the 11 base sports from config/sports.yml" do
    expect(Sport.pluck(:key)).to include(
      "gym", "trail", "road", "strength", "boxing", "padel", "hyrox", "crossfit", "cycling", "swimming", "general"
    )
    boxing = Sport.find_by!(key: "boxing")
    expect(boxing.metrics).to include("rounds", "work_seconds", "rest_seconds")
    expect(boxing.icon).to be_present
    expect(boxing.engine_supported).to be false
  end

  it "has gym first, planned by the engine with strength's metrics (NUTRI-115)" do
    gym = Sport.find_by!(key: "gym")

    expect(Sport.ordered.first).to eq(gym)
    expect(gym).to have_attributes(name: "Gimnasio", icon: "barbell-outline", engine_supported: true, active: true,
                                   session_types: %w[strength conditioning mobility recovery],
                                   metrics: %w[sets reps weight_kg rir rpe rest_seconds])
    expect(Sport.find_by!(key: "strength").icon).not_to eq(gym.icon)
    expect(Sport.distinct.count(:position)).to eq(Sport.count)
  end

  it "is idempotent: a second sync neither duplicates nor changes rows" do
    expect { described_class.sync! }.not_to change { Sport.order(:key).pluck(:key, :position, :metrics) }
  end

  it "restores attributes drifted in the database (upsert by key)" do
    Sport.find_by!(key: "padel").update_columns(icon: nil, metrics: [], position: 99)

    described_class.sync!

    padel = Sport.find_by!(key: "padel")
    expect(padel.icon).to eq("tennisball-outline")
    expect(padel.metrics).to include("sets", "duration_minutes")
    expect(padel.position).to eq(6)
  end

  it "adds new keys and never deletes missing ones" do
    source = Rails.root.join("tmp/sports_catalog_spec.yml")
    File.write(source, [ { "key" => "fencing", "position" => 12, "metrics" => %w[rounds] } ].to_yaml)

    expect { described_class.sync!(source: source) }.to change(Sport, :count).by(1)
    expect(Sport.exists?(key: "boxing")).to be true
  ensure
    FileUtils.rm_f(source)
  end
end
