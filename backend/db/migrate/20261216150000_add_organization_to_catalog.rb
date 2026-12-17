# frozen_string_literal: true

# NUTRI-045: private coach library on the catalog tables. `organization_id`
# NULL means global catalog (every existing row stays global); a value makes
# the row private to that organization. `copied_from_id` has no FK on
# purpose: the source of a duplicate may be deleted later.
class AddOrganizationToCatalog < ActiveRecord::Migration[8.0]
  TABLES = %i[exercises recipes foods].freeze

  def change
    TABLES.each do |table|
      add_reference table, :organization, type: :uuid, null: true, foreign_key: true, index: true
      add_reference table, :created_by, type: :uuid, null: true, index: true,
                                        foreign_key: { to_table: :users, on_delete: :nullify }
      add_column table, :copied_from_id, :uuid, null: true
    end
  end
end
