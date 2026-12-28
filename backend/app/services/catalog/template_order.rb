# frozen_string_literal: true

require "tsort"

module Catalog
  # The templates of db/catalog/templates with every child before the blocks
  # that contain it (NUTRI-114), whatever their order in the files. Raises
  # Catalog::InvalidContent on an unknown child key, a cycle, a tree deeper
  # than Blocks::Schedule::MAX_DEPTH, or a published template made of a draft
  # one (organizations couldn't open what they see inside it).
  class TemplateOrder
    include TSort

    def initialize(entries)
      @entries = entries.index_by(&:key)
    end

    def call
      ordered = tsort
      ordered.each_with_object({}) { |entry, depths| check!(entry, depths) }
      ordered
    rescue TSort::Cyclic => e
      @entries.values.first.fail!("templates contain each other: #{e.message}")
    end

    private

    def tsort_each_node(&)
      @entries.each_value(&)
    end

    def tsort_each_child(entry, &)
      children(entry).each(&)
    end

    def children(entry)
      entry.rows("slots", TemplateRows::SLOT_FIELDS).map do |slot|
        entry.fail!("contains itself") if slot["block"] == entry.key
        @entries[slot["block"]] || entry.fail!("unknown template #{slot["block"].inspect}")
      end
    end

    def check!(entry, depths)
      depths[entry.key] = 1 + (children(entry).map { |child| depths.fetch(child.key) }.max || 0)
      entry.fail!("more than #{Blocks::Schedule::MAX_DEPTH} levels") if depths[entry.key] > Blocks::Schedule::MAX_DEPTH
      return unless published?(entry)

      draft = children(entry).find { |child| !published?(child) }
      entry.fail!("is published but contains the draft #{draft.key}") if draft
    end

    def published?(entry)
      entry.data.fetch("status", TemplateSync::DEFAULT_STATUS) == "published"
    end
  end
end
