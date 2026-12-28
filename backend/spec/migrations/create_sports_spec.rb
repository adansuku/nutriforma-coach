# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261216120000_create_sports.rb")

# NUTRI-049: the migration inserts the base sports itself so that
# `Exercise#sport` / `Profile#sport` validation works right after a deploy
# (`db:prepare`), before `catalog:sports` runs. Only the data step is
# exercised here — the schema step is covered by schema.rb.
RSpec.describe CreateSports do
  let(:yml) { YAML.safe_load_file(Rails.root.join("config/sports.yml")) }

  def insert_base_sports
    migration = described_class.new
    previous = ActiveRecord::Migration.verbose
    ActiveRecord::Migration.verbose = false
    migration.send(:insert_base_sports)
  ensure
    ActiveRecord::Migration.verbose = previous
  end

  # Sports added later (gym, NUTRI-115) come from `catalog:sports`.
  it "ships the same order and engine support as the base sports of config/sports.yml" do
    from_migration = described_class::BASE_SPORTS.map { |key, engine| [ key, engine ] }
    from_yml = yml.sort_by { |s| s.fetch("position") }.map { |s| [ s.fetch("key"), s.fetch("engine_supported") ] }
                  .reject { |key, _| key == "gym" }

    expect(from_migration).to eq(from_yml)
  end

  it "fills an empty table with the 10 active base sports" do
    Sport.delete_all

    insert_base_sports

    expect(Sport.active.ordered.pluck(:key))
      .to eq(%w[trail road strength boxing padel hyrox crossfit cycling swimming general])
    expect(Sport.engine_supported_keys).to contain_exactly("trail", "road", "strength")
    expect(build(:exercise, sport: "boxing")).to be_valid
  end

  it "never overwrites rows that already exist (ON CONFLICT DO NOTHING)" do
    Sport.find_by!(key: "padel").update_columns(position: 42, engine_supported: true)

    expect { insert_base_sports }.not_to change(Sport, :count)

    padel = Sport.find_by!(key: "padel")
    expect([ padel.position, padel.engine_supported, padel.icon ]).to eq([ 42, true, "tennisball-outline" ])
  end
end
