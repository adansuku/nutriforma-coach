# frozen_string_literal: true

# Per-user notification preferences by kind and channel (NUTRI-059). An
# absent row means the default (NotificationCatalog.default), so the table
# only stores what the user changed.
class CreateNotificationPreferences < ActiveRecord::Migration[8.0]
  def change
    create_table :notification_preferences, id: :uuid do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, type: :uuid, index: false
      t.string :kind, null: false
      t.string :channel, null: false
      t.boolean :enabled, null: false, default: true

      t.timestamps
    end

    add_index :notification_preferences, %i[user_id kind channel], unique: true,
                                                                    name: "index_notification_preferences_unique"
  end
end
