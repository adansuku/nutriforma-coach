# frozen_string_literal: true

# Audit trail of the staff's support mode (NUTRI-075): an Admin entering or
# leaving an organization's coach panel, and every write they make there.
# `resource_type`/`resource_id` name the record touched (when known) and
# `detail` the panel action ("blocks#duplicate"). Rows are never updated.
class SupportEvent < ApplicationRecord
  ACTIONS = %w[enter exit create update destroy].freeze

  belongs_to :admin
  belongs_to :organization

  validates :action, inclusion: { in: ACTIONS }

  scope :recent, -> { order(created_at: :desc, id: :desc) }
end
