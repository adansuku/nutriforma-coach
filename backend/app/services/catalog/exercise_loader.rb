# frozen_string_literal: true

module Catalog
  # Loads the global exercises of db/catalog/exercises (NUTRI-114), one file
  # per sport, identified by name. Idempotent, with the rules of the rest of
  # the seed (lib/tasks/catalog.rake): the files' attributes win, the steps
  # are only filled in when empty, stock photos only. Two values are set only
  # when the exercise is created, so staff keep the last word:
  #   status           → published (staff can retire it);
  #   engine_candidate → false (unreviewed: the engine never prescribes it).
  # Nothing missing from the files is deleted. All or nothing: raises
  # Catalog::InvalidContent naming the file and the exercise.
  # `reserved_names`: names the rake task already manages, refused here.
  class ExerciseLoader
    FIELDS = %w[name type muscle_group equipment level metrics instructions].freeze
    SYNCED = %w[type muscle_group equipment level metrics].freeze
    EQUIPMENT = [ nil, "home", "gym" ].freeze

    def self.call(dir: ContentFiles::ROOT.join("exercises"), reserved_names: [])
      new(dir: dir, reserved_names: reserved_names).call
    end

    def initialize(dir:, reserved_names:)
      @entries = ContentFiles.new(dir, list: "exercises", id: "name", fields: FIELDS).entries
      @reserved_names = reserved_names
    end

    def call
      @entries.each { |entry| check!(entry) }
      Exercise.transaction { @entries.each { |entry| save(entry) } }
      @entries.size
    end

    private

    # What the content needs beyond the model's validations.
    def check!(entry)
      entry.fail!("the name belongs to the base catalog") if @reserved_names.include?(entry.key)
      entry.fail!("the file has no `sport`") if entry.sport.blank?
      entry.fail!("unknown type: #{entry["type"].inspect}") unless Exercise::TYPES.include?(entry["type"])
      entry.fail!("unknown muscle_group: #{entry["muscle_group"].inspect}") unless Exercise::MUSCLE_GROUPS.include?(entry["muscle_group"])
      entry.fail!("unknown equipment: #{entry["equipment"].inspect}") unless EQUIPMENT.include?(entry["equipment"])
      entry.fail!("needs at least one metric") unless entry["metrics"].is_a?(Array) && entry["metrics"].any?
      entry.fail!("has no instructions") if entry["instructions"].blank?
    end

    def save(entry)
      exercise = existing[entry.key] || Exercise.new(name: entry.key, status: "published", engine_candidate: false)
      exercise.assign_attributes(sport: entry.sport, **entry.data.slice(*SYNCED))
      exercise.instructions = entry["instructions"].strip if exercise.instructions.blank?
      CatalogImagePool.assign(exercise, CatalogImagePool.for_exercise(type: entry["type"], equipment: entry["equipment"]))
      exercise.save!
    rescue ActiveRecord::RecordInvalid => e
      entry.fail!(e.record.errors.full_messages.to_sentence)
    end

    def existing
      @existing ||= Exercise.global.where(name: @entries.map(&:key)).index_by(&:name)
    end
  end
end
