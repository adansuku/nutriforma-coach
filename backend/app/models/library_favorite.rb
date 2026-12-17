# frozen_string_literal: true

# A user's favorite library item (NUTRI-045). Per user, not per organization.
# See docs/02-datos/esquema-bd.md → LIBRARY_FAVORITE.
class LibraryFavorite < ApplicationRecord
  ITEM_TYPES = %w[Exercise Recipe Food].freeze

  belongs_to :user
  # `optional` + explicit presence below: the default presence check would
  # constantize an arbitrary `item_type` before the inclusion check runs.
  belongs_to :item, polymorphic: true, optional: true

  validates :item_type, inclusion: { in: ITEM_TYPES }
  validates :item, presence: true, if: -> { ITEM_TYPES.include?(item_type) }
  validates :item_id, uniqueness: { scope: %i[user_id item_type] }
end
