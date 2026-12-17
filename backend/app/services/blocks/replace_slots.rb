# frozen_string_literal: true

module Blocks
  # Replaces a composite block's slots (NUTRI-046) with
  # `[{ child_block_id:, day_offset: }, ...]`. The array order is the order
  # within each day: `position` is renumbered 0..n-1 per day_offset. Raises
  # ActiveRecord::RecordInvalid on the block (`slots` error) when the list
  # is malformed, a child is not a block of the same organization, a child
  # is the block itself or one of its ancestors (`cycle`), or the resulting
  # tree, counting the blocks above it, is deeper than
  # Blocks::Schedule::MAX_DEPTH (`too_deep`). Kind and day_offset rules
  # raise on the slot row (BlockSlot). Runs inside Blocks::SaveBlock's
  # transaction.
  class ReplaceSlots
    def initialize(block, rows)
      @block = block
      @rows = rows
    end

    def call
      fail_with(:invalid_list) unless well_formed?
      children = Block.where(organization_id: @block.organization_id, id: child_ids).index_by(&:id)
      fail_with(:outside_organization) unless (child_ids - children.keys).empty?
      ancestry = AncestryQuery.new(@block.id)
      fail_with(:cycle) if child_ids.include?(@block.id) || ancestry.ids.intersect?(child_ids)

      BlockSlot.where(parent_block_id: @block.id).delete_all
      create_slots(children)
      @block.slots.reset
      fail_with(:too_deep) if depth + ancestry.levels > Schedule::MAX_DEPTH
    end

    private

    def create_slots(children)
      next_position = Hash.new(0)
      rows.each do |row|
        day = Integer(row[:day_offset].to_s, 10, exception: false) || row[:day_offset]
        BlockSlot.create!(parent_block: @block, child_block: children.fetch(row[:child_block_id]),
                          day_offset: day, position: next_position[day])
        next_position[day] += 1
      end
    end

    def depth
      Schedule.new(TreeQuery.call(@block)).depth
    rescue Schedule::TooDeep
      Float::INFINITY
    end

    def well_formed?
      @rows.is_a?(Array) && @rows.all? { |row| row.is_a?(Hash) && row.with_indifferent_access[:child_block_id].present? }
    end

    def rows
      @normalized ||= @rows.map do |row|
        row.with_indifferent_access.tap { |r| r[:child_block_id] = r[:child_block_id].to_s.downcase }
      end
    end

    def child_ids
      rows.map { |row| row[:child_block_id] }.uniq
    end

    def fail_with(error)
      @block.errors.add(:slots, error)
      raise ActiveRecord::RecordInvalid, @block
    end
  end
end
