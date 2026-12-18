# frozen_string_literal: true

# Dedupe keys of notifications sent without an in-app notice (NUTRI-059
# review). When a user turns in-app off, there is no Notice row to remember a
# dedupe key, so this table keeps the email/push from repeating.
class CreateNotificationDeliveries < ActiveRecord::Migration[8.0]
  def change
    create_table :notification_deliveries, id: :uuid do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, type: :uuid, index: false
      t.string :dedupe_key, null: false

      t.datetime :created_at, null: false
    end

    add_index :notification_deliveries, %i[user_id dedupe_key], unique: true
  end
end
