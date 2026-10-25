# frozen_string_literal: true

# Needed by BackofficeSearchQuery so "salmon" matches "Salmón" — the seed
# catalog uses accented Spanish names (lib/tasks/catalog.rake). Additive,
# reversible: native Postgres extension, no data touched.
class EnableUnaccentExtension < ActiveRecord::Migration[8.0]
  def change
    enable_extension "unaccent"
  end
end
