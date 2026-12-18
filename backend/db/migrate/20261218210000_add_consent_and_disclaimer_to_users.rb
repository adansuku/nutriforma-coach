# frozen_string_literal: true

# GDPR consent and medical-notice acceptance (NUTRI-034). All nullable:
# existing accounts have none recorded.
class AddConsentAndDisclaimerToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :consented_at, :datetime
    add_column :users, :disclaimer_version, :integer
    add_column :users, :disclaimer_accepted_at, :datetime
  end
end
