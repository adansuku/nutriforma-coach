# frozen_string_literal: true

# Syncs config/sports.yml into the `sports` table (NUTRI-049). Idempotent
# upsert by `key`: re-running it updates attributes in place and never
# deletes rows (a sport dropped from the yml stays in the table; deactivate
# it with `active: false` instead, since profiles/exercises reference it).
class SportCatalog
  SOURCE = Rails.root.join("config/sports.yml")
  ATTRIBUTES = %w[icon session_types metrics engine_supported position active].freeze

  def self.sync!(source: SOURCE)
    new(source).sync!
  end

  def initialize(source)
    @source = source
  end

  def sync!
    Sport.transaction do
      entries.map do |attrs|
        sport = Sport.find_or_initialize_by(key: attrs.fetch("key"))
        sport.assign_attributes(attrs.slice(*ATTRIBUTES))
        sport.save!
        sport
      end
    end
  end

  private

  def entries
    YAML.safe_load_file(@source)
  end
end
