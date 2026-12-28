# frozen_string_literal: true

# NUTRI-043: account role. Every existing user becomes an athlete (default);
# `coach` marks a professional account. Additive and reversible.
class AddRoleToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :role, :string, null: false, default: "athlete"
    add_index :users, :role
  end
end
