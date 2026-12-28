# frozen_string_literal: true

module Catalog
  # Reads the YAML files of a db/catalog folder (NUTRI-114), in name order,
  # as a flat list of Catalog::Entry. Each file is
  # `{ sport: <key>, <list>: [ { <id>: …, … } ] }`; a folder without files is
  # an empty list. Raises Catalog::InvalidContent on broken YAML, an unknown
  # field, an entry without its id or an id used twice in the folder.
  class ContentFiles
    ROOT = Rails.root.join("db/catalog")

    # dir: folder; list: the file's list key; id: the field that identifies
    # an entry; fields: every field an entry may have.
    def initialize(dir, list:, id:, fields:)
      @dir = dir
      @list = list
      @id = id
      @fields = fields
    end

    def entries
      @entries ||= Dir.glob(File.join(@dir, "*.yml")).sort.flat_map { |path| read(path) }.tap { |all| refuse_repeated!(all) }
    end

    private

    def read(path)
      file = File.basename(path)
      content = parse(path, file)
      unless content.is_a?(Hash) && (content.keys - [ "sport", @list ]).empty? && content[@list].is_a?(Array)
        raise InvalidContent.new(file: file, message: "must have `#{@list}` (a list) and, optionally, `sport`")
      end

      content[@list].map { |data| entry(file, content["sport"], data) }
    end

    def parse(path, file)
      YAML.safe_load_file(path)
    rescue Psych::Exception => e
      raise InvalidContent.new(file: file, message: e.message)
    end

    def entry(file, sport, data)
      key = data[@id] if data.is_a?(Hash)
      raise InvalidContent.new(file: file, message: "an entry has no `#{@id}`") unless key.is_a?(String) && key.present?

      Entry.new(file: file, sport: sport, key: key, data: data).tap do |entry|
        unknown = data.keys - @fields
        entry.fail!("unknown fields: #{unknown.join(", ")}") if unknown.any?
      end
    end

    def refuse_repeated!(entries)
      entries.group_by(&:key).each_value do |same|
        same.last.fail!("`#{@id}` is used more than once (also in #{same.first.file})") if same.many?
      end
    end
  end
end
