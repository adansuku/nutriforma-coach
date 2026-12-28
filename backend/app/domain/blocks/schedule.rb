# frozen_string_literal: true

module Blocks
  # Expands a block tree into the sessions it schedules (NUTRI-046). Pure
  # Ruby: it receives the tree already built (Node/Slot values; the database
  # side is Blocks::TreeQuery) and never loads anything.
  #
  #   entries     → [{ day_offset:, session_block_id:, position: }], sorted by
  #                 day_offset then position; `position` is 0.. within each
  #                 day, ordered by the slots' order along the path.
  #                 Training sessions only (a nutrition tree has none).
  #   leaves      → [{ day_offset:, block_id:, kind:, position: }], same order
  #                 and numbering, for any kind (NUTRI-048): the training
  #                 sessions, or the nutrition days and meals of a nutrition
  #                 tree. What Calendar::ApplyBlock lays on dates.
  #   length_days → session, meal and nutrition day 1; training or nutrition
  #                 week 7; program = max(child offset + child length)
  #                 rounded up to whole weeks (an empty program is 0).
  #   depth       → levels of the tree (a session alone is 1).
  #
  # A tree deeper than MAX_DEPTH raises TooDeep (also the guard against a
  # cycle fed through a loader).
  class Schedule
    MAX_DEPTH = 4
    DAYS_IN_WEEK = 7
    SESSION_KIND = "training_session"
    LEAF_KINDS = %w[training_session meal nutrition_day].freeze
    ONE_DAY_KINDS = %w[training_session meal nutrition_day].freeze
    WEEK_KINDS = %w[training_week nutrition_week].freeze

    class TooDeep < StandardError; end

    Node = Data.define(:id, :kind, :slots) do
      def initialize(id:, kind:, slots: [])
        super
      end
    end
    Slot = Data.define(:day_offset, :position, :child)

    def initialize(root)
      @root = root
    end

    def depth
      @depth ||= depth_of(@root, 1)
    end

    def entries
      @entries ||= leaves.select { |leaf| leaf[:kind] == SESSION_KIND }.map do |leaf|
        { day_offset: leaf[:day_offset], session_block_id: leaf[:block_id], position: leaf[:position] }
      end
    end

    def leaves
      depth
      @leaves ||= number_within_days(expand(@root, 0, []))
    end

    def length_days
      depth
      @length_days ||= length_of(@root)
    end

    private

    def depth_of(node, level)
      raise TooDeep, "block tree deeper than #{MAX_DEPTH} levels" if level > MAX_DEPTH

      ([ level ] + node.slots.map { |slot| depth_of(slot.child, level + 1) }).max
    end

    # Raw leaves with the absolute day and the path of slot keys from the
    # root, used to order the leaves of the same day.
    def expand(node, day, path)
      return [ { day: day, path: path, id: node.id, kind: node.kind } ] if LEAF_KINDS.include?(node.kind)

      node.slots.flat_map do |slot|
        expand(slot.child, day + slot.day_offset, path + [ [ slot.day_offset, slot.position ] ])
      end
    end

    def number_within_days(raw)
      next_position = Hash.new(0)
      raw.each_with_index.sort_by { |entry, index| [ entry[:day], entry[:path], index ] }.map do |entry, _index|
        position = next_position[entry[:day]]
        next_position[entry[:day]] += 1
        { day_offset: entry[:day], block_id: entry[:id], kind: entry[:kind], position: position }
      end
    end

    def length_of(node)
      return 1 if ONE_DAY_KINDS.include?(node.kind)
      return DAYS_IN_WEEK if WEEK_KINDS.include?(node.kind)

      span = node.slots.map { |slot| slot.day_offset + length_of(slot.child) }.max || 0
      (span.to_f / DAYS_IN_WEEK).ceil * DAYS_IN_WEEK
    end
  end
end
