# frozen_string_literal: true

# Whether the client may swap exercises / recipes (NUTRI-054). Default true
# keeps the behaviour of the rows that already exist (provisional).
class AddAllowSubstitutions < ActiveRecord::Migration[8.0]
  def change
    %i[blocks sessions meals].each do |table|
      add_column table, :allow_substitutions, :boolean, null: false, default: true
    end
  end
end
