# frozen_string_literal: true

module Blocks
  # Builds the Blocks::Schedule tree (Node/Slot values) of a block from the
  # database (NUTRI-046): one query per level, slots ordered by day_offset,
  # position, id. It loads at most Schedule::MAX_DEPTH + 1 levels, so a tree
  # that is too deep (or a cycle in bad data) still ends and Schedule
  # reports it as TooDeep. A block shared by several parents is loaded once.
  #   call(block) → its Node
  #   all(blocks) → { block id => Node }, with the same queries whatever the
  #                 number of blocks (NUTRI-114)
  class TreeQuery
    def self.call(block)
      all([ block ]).fetch(block.id)
    end

    def self.all(blocks)
      new(blocks).call
    end

    def initialize(blocks)
      @blocks = blocks
    end

    def call
      load_levels
      @blocks.to_h { |block| [ block.id, build(block.id, block.kind, 1) ] }
    end

    private

    def load_levels
      @slots = {}
      frontier = @blocks.map(&:id)
      Schedule::MAX_DEPTH.times do
        rows = slot_rows(frontier - @slots.keys)
        break if rows.empty?

        frontier.each { |id| @slots[id] ||= [] }
        rows.each { |row| @slots[row[:parent]] << row }
        frontier = rows.map { |row| row[:child] }.uniq
      end
    end

    def slot_rows(parent_ids)
      return [] if parent_ids.empty?

      BlockSlot.joins(:child_block).where(parent_block_id: parent_ids)
               .order(:day_offset, :position, :id)
               .pluck(:parent_block_id, :child_block_id, "blocks.kind", :day_offset, :position)
               .map { |parent, child, kind, day, position| { parent:, child:, kind:, day:, position: } }
    end

    def build(id, kind, level)
      rows = level > Schedule::MAX_DEPTH ? [] : @slots.fetch(id, [])
      slots = rows.map do |row|
        Schedule::Slot.new(day_offset: row[:day], position: row[:position],
                           child: build(row[:child], row[:kind], level + 1))
      end
      Schedule::Node.new(id: id, kind: kind, slots: slots)
    end
  end
end
