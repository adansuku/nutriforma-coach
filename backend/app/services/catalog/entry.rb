# frozen_string_literal: true

module Catalog
  # One exercise or template of a db/catalog file (NUTRI-114).
  #   file → the file's base name; sport → the file's `sport` (nil: none)
  #   key  → what identifies the entry (an exercise's name, a template's key)
  #   data → its fields, as written (string keys)
  Entry = Data.define(:file, :sport, :key, :data) do
    def fail!(message)
      raise InvalidContent.new(file: file, key: key, message: message)
    end

    def [](field)
      data[field]
    end

    # The rows of a list field ([] when absent), each with only known keys.
    def rows(field, allowed)
      rows = data.fetch(field, [])
      fail!("`#{field}` must be a list of objects") unless rows.is_a?(Array) && rows.all?(Hash)

      rows.each do |row|
        unknown = row.keys - allowed
        fail!("unknown #{field} fields: #{unknown.join(", ")}") if unknown.any?
      end
    end
  end
end
