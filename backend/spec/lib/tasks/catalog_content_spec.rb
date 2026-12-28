# frozen_string_literal: true

require "rails_helper"

# NUTRI-114: the real files of db/catalog. The first group reads the YAML
# only (fast, lists every problem at once); the last example loads it all.
# Content and minimums are PROVISIONAL until the expert partner reviews them.
RSpec.describe "db/catalog content" do
  def entries(folder, list, id, fields)
    Catalog::ContentFiles.new(Catalog::ContentFiles::ROOT.join(folder), list: list, id: id, fields: fields).entries
  end

  def exercises
    @exercises ||= entries("exercises", "exercises", "name", Catalog::ExerciseLoader::FIELDS)
  end

  def templates
    @templates ||= entries("templates", "templates", "key", Catalog::TemplateLoader::FIELDS)
  end

  # "file: key: problem" for each entry the block reports a problem of.
  def problems(list)
    list.flat_map { |entry| Array(yield(entry)).compact.map { |problem| "#{entry.file}: #{entry.key}: #{problem}" } }
  end

  def rows(entry, field)
    entry.data.fetch(field, [])
  end

  def comparable(name)
    I18n.transliterate(name).downcase.gsub(/[^a-z0-9]+/, " ").strip
  end

  describe "files" do
    let(:sports) { YAML.safe_load_file(Rails.root.join("config/sports.yml")).index_by { |sport| sport["key"] } }
    # Without the level suffix of the engine's strength exercises.
    let(:base_names) { Catalog::ExerciseData::STEPS.keys }
    let(:leveled_names) { base_names.product([ "", " (iniciación)", " (intermedio)", " (avanzado)" ]).map(&:join) }
    let(:recipe_names) { Catalog::RecipeData::SLOTS.keys + Catalog::RecipeData::NEW.map(&:first) }

    it "have exercises with a known type, muscle group, equipment, level and 2 to 4 steps" do
      expect(problems(exercises) do |entry|
        steps = entry["instructions"].to_s.lines.map(&:strip).compact_blank.size
        [ ("type" unless Exercise::TYPES.include?(entry["type"])),
          ("muscle_group" unless Exercise::MUSCLE_GROUPS.include?(entry["muscle_group"])),
          ("equipment" unless Catalog::ExerciseLoader::EQUIPMENT.include?(entry["equipment"])),
          ("level" unless [ nil, *Exercise::LEVELS ].include?(entry["level"])), ("#{steps} steps" unless steps.between?(2, 4)) ]
      end).to eq([])
    end

    it "have exercises of a known sport, prescribed with some of its metrics" do
      expect(problems(exercises) do |entry|
        sport = sports[entry.sport] or next "sport"
        unknown = Array(entry["metrics"]) - sport["metrics"]
        [ ("no metrics" if entry["metrics"].blank?), ("metrics #{unknown}" if unknown.any?) ]
      end).to eq([])
    end

    it "have no exercise repeated, not even with other accents or case, nor one of the base catalog" do
      taken = base_names.index_by { |name| comparable(name) }
      expect(problems(exercises) do |entry|
        repeated = taken[comparable(entry.key)]
        taken[comparable(entry.key)] = entry.key
        "same as #{repeated}" if repeated
      end).to eq([])
    end

    it "have templates with a kind, a name of their own, a description and a session type of their sport" do
      names = templates.map { |entry| comparable(entry["name"].to_s) }.tally
      expect(problems(templates) do |entry|
        sport = entry.data.fetch("sport", entry.sport)
        session_types = sports.dig(sport, "session_types")
        [ ("key format" unless entry.key.match?(/\A[a-z0-9]+(-[a-z0-9]+)*\z/)),
          ("kind" unless Block::KINDS.include?(entry["kind"])), ("status" unless entry.data.fetch("status", "published").in?(Block::STATUSES)),
          ("name" unless entry["name"].to_s.length.between?(1, Block::MAX_NAME_LENGTH)),
          ("repeated name" if names[comparable(entry["name"].to_s)] > 1), ("description" if entry["description"].blank?),
          ("sport" if sport ? !sports.key?(sport) : Block::TRAINING_KINDS.include?(entry["kind"])),
          ("session_type" if (entry["kind"] == "training_session") != session_types.to_a.include?(entry["session_type"])) ]
      end).to eq([])
    end

    it "have templates that only name exercises, recipes and templates that exist" do
      exercise_names = leveled_names + exercises.map(&:key)
      keys = templates.map(&:key)
      expect(problems(templates) do |entry|
        (rows(entry, "exercises").pluck("exercise") - exercise_names) + (rows(entry, "recipes").pluck("recipe") - recipe_names) +
          (rows(entry, "slots").pluck("block") - keys)
      end).to eq([])
    end

    it "have templates with rows of their kind, and metrics of their sport" do
      field = { "training_session" => "exercises", "meal" => "recipes", "nutrition_day" => "recipes" }
      expect(problems(templates) do |entry|
        metrics = sports.dig(entry.data.fetch("sport", entry.sport), "metrics").to_a
        unknown = rows(entry, "exercises").flat_map { |row| row.fetch("metrics", {}).keys } - metrics
        filled = %w[exercises recipes slots].select { |list| rows(entry, list).any? }
        [ ("rows #{filled}" if filled != [ field.fetch(entry["kind"], "slots") ]), ("metrics #{unknown}" if unknown.any?) ]
      end).to eq([])
    end
  end

  # Everything that needs the database, in one seed: base catalog alone,
  # then with the files, then again.
  describe "catalog:seed" do
    # Exercises each sport must have in all (strength: only from the files).
    # Gym has none of its own: it shares the strength ones (NUTRI-115).
    minimums = { "padel" => 25, "boxing" => 20, "hyrox" => 20, "crossfit" => 20, "trail" => 10, "road" => 10,
                 "cycling" => 10, "swimming" => 10, "general" => 10, "strength" => 60 }.freeze

    def engine_candidates
      user = create(:profile, sport: "strength").user
      GenerateTrainingPlan.new(user).send(:exercise_candidates).map(&:attributes).sort_by { |row| row["id"] }
    end

    def catalog_dump
      [ Exercise, Recipe, Food, RecipeFood, Block, BlockExercise, BlockRecipe, BlockSlot ]
        .to_h { |model| [ model.name, model.order(:id).map(&:attributes) ] }
    end

    it "gives every sport its exercises and templates, leaves the engine alone and is idempotent" do
      files = Catalog::ContentFiles::ROOT
      stub_const("Catalog::ContentFiles::ROOT", files.join("none"))
      seed_catalog!
      candidates = engine_candidates
      base = Exercise.pluck(:id)
      expect(Block.global).to be_empty

      stub_const("Catalog::ContentFiles::ROOT", files)
      seed_catalog!

      expect(engine_candidates).to eq(candidates)
      added = Exercise.global.published.where.not(id: base)
      expect(added.count).to eq(exercises.size)
      totals = Exercise.global.published.group(:sport).count.merge("strength" => added.where(sport: "strength").count)
      expect(minimums.reject { |sport, minimum| totals.fetch(sport, 0) >= minimum }).to eq({}), totals.inspect
      expect(totals["trail"] + totals["road"]).to be >= 20

      published = Block.global.published.group(:sport).count
      sports = Sport.active.pluck(:key)
      expect(sports.reject { |sport| published.values_at(*Sport.content_keys(sport)).compact.sum >= 2 }).to eq([])
      expect(sports - minimums.keys).to eq(%w[gym])
      expect(Sport.content_keys("gym") & minimums.keys).to eq(%w[strength])

      Block.global.find_each do |block|
        schedule = Blocks::Schedule.new(Blocks::TreeQuery.call(block))
        options = Calendar::ApplyOptions.parse(starts_on: "2027-01-04", meal_type: ("lunch" if block.kind == "meal"))
        expansion = Calendar::BlockExpansion.new(block: block, options: options)
        expect(schedule.leaves).not_to be_empty, block.catalog_key
        expect(schedule.length_days).to be_positive, block.catalog_key
        expect(expansion.sessions.map(&:exercises) + expansion.meals.map { |meal| [ meal ] })
          .to all(be_present).and(be_present), block.catalog_key
      end

      before = catalog_dump
      seed_catalog!
      expect(catalog_dump).to eq(before)
    end
  end
end
