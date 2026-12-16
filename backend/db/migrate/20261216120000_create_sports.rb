# frozen_string_literal: true

# Sports catalog (NUTRI-049): the source of truth for which sports exist,
# their session types and prescription metrics. Display names live in i18n
# (`sports.names.<key>`), not here. The 10 base keys are inserted right away
# so `Exercise#sport`/`Profile#sport` validation works after `db:prepare`
# even before `catalog:sports` runs; `SportCatalog.sync!` fills the rest
# (icon, session types, metrics) from config/sports.yml.
class CreateSports < ActiveRecord::Migration[8.0]
  BASE_SPORTS = [
    [ "trail", true ], [ "road", true ], [ "strength", true ], [ "boxing", false ],
    [ "padel", false ], [ "hyrox", false ], [ "crossfit", false ], [ "cycling", false ],
    [ "swimming", false ], [ "general", false ]
  ].freeze

  def up
    create_table :sports, id: :uuid do |t|
      t.string :key, null: false
      t.string :icon
      t.string :session_types, array: true, default: [], null: false
      t.string :metrics, array: true, default: [], null: false
      t.boolean :engine_supported, default: false, null: false
      t.integer :position, default: 0, null: false
      t.boolean :active, default: true, null: false

      t.timestamps
    end
    add_index :sports, :key, unique: true

    insert_base_sports
  end

  def down
    drop_table :sports
  end

  private

  def insert_base_sports
    values = BASE_SPORTS.each_with_index.map do |(key, engine_supported), index|
      "(#{quote(key)}, #{engine_supported}, #{index + 1}, true, NOW(), NOW())"
    end
    execute <<~SQL.squish
      INSERT INTO sports (key, engine_supported, position, active, created_at, updated_at)
      VALUES #{values.join(', ')}
      ON CONFLICT (key) DO NOTHING
    SQL
  end

  def quote(value)
    connection.quote(value)
  end
end
