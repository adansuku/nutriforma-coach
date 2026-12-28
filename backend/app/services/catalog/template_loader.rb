# frozen_string_literal: true

module Catalog
  # Syncs the global block templates of db/catalog/templates (NUTRI-114), one
  # file per sport plus the nutrition ones: the only writer of global blocks.
  # See Catalog::TemplateSync for what happens to each one. A template is
  # retired with `status: draft`; nothing missing from the files is deleted.
  # All or nothing: raises Catalog::InvalidContent naming file and key.
  # → Report: how many were created, updated and left unchanged.
  class TemplateLoader
    FIELDS = %w[key kind name description session_type tags sport status exercises recipes slots].freeze
    Report = Data.define(:created, :updated, :unchanged)

    def self.call(dir: ContentFiles::ROOT.join("templates"))
      new(dir: dir).call
    end

    def initialize(dir:)
      @entries = ContentFiles.new(dir, list: "templates", id: "key", fields: FIELDS).entries
    end

    def call
      ordered = TemplateOrder.new(@entries).call
      outcomes = Block.transaction { ordered.map { |entry| sync(entry) } }.tally
      Report.new(created: outcomes.fetch(:created, 0), updated: outcomes.fetch(:updated, 0),
                 unchanged: outcomes.fetch(:unchanged, 0))
    end

    private

    def sync(entry)
      sync = TemplateSync.new(entry, block: blocks[entry.key], rows: rows.call(entry))
      sync.call.tap { blocks[entry.key] = sync.block }
    end

    def blocks
      @blocks ||= Block.global.where(catalog_key: @entries.map(&:key))
                       .includes(:block_exercises, :block_recipes, :slots).index_by(&:catalog_key)
    end

    def rows
      @rows ||= TemplateRows.new(blocks)
    end
  end
end
