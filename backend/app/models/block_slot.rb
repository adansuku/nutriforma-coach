# frozen_string_literal: true

# A block placed inside a composite block (NUTRI-046), on a day relative to
# the parent's start:
#   - week    ← training_session children, day_offset 0..6;
#   - program ← training_week or training_program children, day_offset ≥ 0
#               and a multiple of 7 (children start on a week boundary).
# A session has exercises, never slots. The child belongs to the same
# organization and is never the parent itself; deeper cycles and the depth
# cap are checked by Blocks::SaveBlock (they need the whole tree).
# See docs/02-datos/esquema-bd.md → BLOCK_SLOT.
class BlockSlot < ApplicationRecord
  CHILD_KINDS = {
    "training_week" => %w[training_session],
    "training_program" => %w[training_week training_program]
  }.freeze
  DAYS_IN_WEEK = 7

  belongs_to :parent_block, class_name: "Block", inverse_of: :slots
  belongs_to :child_block, class_name: "Block", inverse_of: :parent_slots

  validates :day_offset, numericality: { only_integer: true, greater_than_or_equal_to: 0,
                                         less_than_or_equal_to: BlockExercise::MAX_INTEGER }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :composition_rules, if: -> { parent_block && child_block }

  private

  def composition_rules
    allowed = CHILD_KINDS[parent_block.kind]
    return errors.add(:parent_block, :not_composite) if allowed.nil?
    return errors.add(:child_block, :itself) if child_block_id.present? && child_block_id == parent_block_id
    return errors.add(:child_block, :other_organization) if child_block.organization_id != parent_block.organization_id

    errors.add(:child_block, :wrong_kind, kind: Block.kind_name(child_block.kind)) unless allowed.include?(child_block.kind)
    day_offset_fits_parent if day_offset.is_a?(Integer)
  end

  def day_offset_fits_parent
    if parent_block.kind == "training_week"
      errors.add(:day_offset, :outside_week) if day_offset >= DAYS_IN_WEEK
    elsif (day_offset % DAYS_IN_WEEK).nonzero?
      errors.add(:day_offset, :not_week_start)
    end
  end
end
