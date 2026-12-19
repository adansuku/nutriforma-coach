# frozen_string_literal: true

# A page of the internal team manual (NUTRI-040), written in Markdown.
# `key` identifies a seeded entry (file name in db/manual); entries written in
# the panel have none. See SeedManualEntries.
class ManualEntry < ApplicationRecord
  # Closed list, in the order the index shows them. Names via i18n.
  CATEGORIES = %w[training nutrition tracking catalog ai accounts coaching operations].freeze

  validates :title, :body, presence: true
  validates :category, inclusion: { in: CATEGORIES }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0,
                                       less_than_or_equal_to: 9_999 }
  validates :key, uniqueness: true, allow_nil: true

  scope :in_reading_order, -> { in_order_of(:category, CATEGORIES).order(:position, :title) }
end
