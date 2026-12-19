# frozen_string_literal: true

# Loads the internal manual from Markdown files (NUTRI-040): YAML front matter
# (`title`, `category`, `position`) plus the body; the file name is the key.
# Only missing keys are created, so edits made in the panel are never lost.
class SeedManualEntries
  DIRECTORY = Rails.root.join("db/manual")
  FRONT_MATTER = /\A---\s*\n(?<header>.*?)\n---\s*\n(?<body>.*)\z/m

  InvalidFile = Class.new(StandardError)

  def self.call(directory: DIRECTORY)
    new(directory).call
  end

  def initialize(directory)
    @directory = directory
  end

  # Returns the entries created.
  def call
    ManualEntry.transaction do
      Dir.glob(File.join(@directory, "*.md")).sort.filter_map { |path| create_missing(path) }
    end
  end

  private

  def create_missing(path)
    key = File.basename(path, ".md")
    return if ManualEntry.exists?(key: key)

    ManualEntry.create!(key: key, **attributes_from(path))
  rescue ActiveRecord::RecordInvalid, Psych::Exception => e
    raise InvalidFile, "#{path}: #{e.message}"
  end

  def attributes_from(path)
    match = FRONT_MATTER.match(File.read(path, encoding: "UTF-8"))
    header = match && YAML.safe_load(match[:header])
    raise InvalidFile, "#{path}: missing front matter" unless header.is_a?(Hash)

    { title: header["title"], category: header["category"], position: header.fetch("position", 0),
      body: match[:body].strip }
  end
end
