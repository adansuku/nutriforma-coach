# frozen_string_literal: true

module Catalog
  # Writes one template of db/catalog/templates as a global block
  # (NUTRI-114). The file is the source of truth:
  #   :created   → a new block (no organization, `catalog_key` = its key);
  #   :updated   → same block, attributes and rows replaced, version + 1;
  #   :unchanged → nothing is written (same version, updated_at and rows).
  # Raises Catalog::InvalidContent when the block or a row is not valid.
  class TemplateSync
    DEFAULT_STATUS = "published"
    ATTRIBUTES = %w[kind name description session_type].freeze
    ROW_EXCLUDED = Blocks::DuplicateBlock::ROW_EXCLUDED

    attr_reader :block

    # block: the stored template (its rows preloaded) or nil; rows:
    # TemplateRows#call.
    def initialize(entry, block:, rows:)
      @entry = entry
      @block = block || Block.new(catalog_key: entry.key)
      @rows = rows
    end

    def call
      @block.assign_attributes(attributes)
      return :unchanged unless @block.changed? || content(@rows) != content(stored_rows)

      outcome = @block.new_record? ? :created : :updated
      @block.version += 1 if @block.persisted?
      write
      outcome
    rescue ActiveRecord::RecordInvalid => e
      @entry.fail!(e.record.errors.full_messages.to_sentence)
    end

    private

    def attributes
      ATTRIBUTES.index_with { |field| @entry[field] }
                .merge("sport" => @entry.data.fetch("sport", @entry.sport), "tags" => @entry["tags"],
                       "status" => @entry.data.fetch("status", DEFAULT_STATUS))
    end

    def stored_rows
      @block.block_exercises.to_a + @block.block_recipes.to_a + @block.slots.to_a
    end

    def content(rows)
      rows.map { |row| [ row.class.name, row.attributes.except(*ROW_EXCLUDED) ] }
    end

    def write
      @block.save!
      stored_rows.each(&:delete)
      @rows.each do |row|
        row.is_a?(BlockSlot) ? row.parent_block = @block : row.block = @block
        row.save!
      end
    end
  end
end
