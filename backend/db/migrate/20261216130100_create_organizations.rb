# frozen_string_literal: true

# NUTRI-043: a coach's business. A solo coach is a one-person organization;
# a club or studio has several members.
class CreateOrganizations < ActiveRecord::Migration[8.0]
  def change
    create_table :organizations, id: :uuid do |t|
      t.string :name, null: false

      t.timestamps
    end
  end
end
