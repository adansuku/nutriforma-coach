# frozen_string_literal: true

module Blocks
  # The blocks that contain a block, directly or through other blocks
  # (NUTRI-046), walking block_slots upwards one query per level and at most
  # Schedule::MAX_DEPTH levels (bad data with a cycle still ends).
  #   ids    → Set of every ancestor id
  #   levels → length of the longest chain of ancestors above the block
  class AncestryQuery
    def initialize(block_id)
      @block_id = block_id
    end

    def ids
      load
      @ids
    end

    def levels
      load
      @levels
    end

    private

    def load
      return if defined?(@ids)

      @ids = Set.new
      @levels = 0
      frontier = [ @block_id ]
      Schedule::MAX_DEPTH.times do
        frontier = BlockSlot.where(child_block_id: frontier).distinct.pluck(:parent_block_id)
        break if frontier.empty?

        @levels += 1
        @ids.merge(frontier)
      end
    end
  end
end
