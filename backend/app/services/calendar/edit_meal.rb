# frozen_string_literal: true

module Calendar
  # Point edit of a meal of a client's plan (NUTRI-048). Not an operation
  # (not undoable) and never touches the block it came from; the row keeps
  # its `origin` and `source_block_id`.
  #
  #   attributes → any of recipe_id (published global or of the
  #                organization), servings (> 0), type, time ("HH:MM"),
  #                notes, allow_substitutions.
  # A new recipe holding an allergen the client declared is refused; one
  # that misses the client's diet is written with a warning
  # (Calendar::BlockChecks, same rules as applying a block).
  # → Result(meal:, warnings:).
  # Errors: ActiveRecord::RecordNotFound (link of another organization or
  # meal of another user), ActiveRecord::RecordInvalid (column rules),
  # Calendar::Error client_not_active, recipe_not_available,
  # invalid_servings, allergen_conflict.
  class EditMeal
    include ClientLock

    ATTRIBUTES = %i[recipe_id servings type time notes allow_substitutions].freeze
    Result = Data.define(:meal, :warnings)

    def initialize(organization:, coach_client:, meal:, attributes: {})
      @organization = organization
      @coach_client = coach_client
      @meal = meal
      @attributes = attributes.to_h.symbolize_keys.slice(*ATTRIBUTES)
    end

    def call
      ensure_client!(@organization, @coach_client)
      raise ActiveRecord::RecordNotFound unless @meal.nutrition_plan.user_id == @coach_client.client_id

      check_servings!
      warnings = check_recipe!
      @meal.update!(@attributes) if @attributes.any?
      # NUTRI-059: at most one notice per meal and hour (point edits come in bursts).
      Notify::ToClient.call(link: @coach_client, kind: "plan_updated",
                            dedupe_key: "plan_updated:meal:#{@meal.id}:#{Time.current.to_i / 3600}")
      Result.new(meal: @meal.reload, warnings: warnings)
    end

    private

    def check_servings!
      return unless @attributes.key?(:servings)

      servings = Float(@attributes[:servings].to_s, exception: false)
      raise Error, :invalid_servings unless servings&.positive?

      @attributes[:servings] = servings
    end

    def check_recipe!
      return [] unless @attributes.key?(:recipe_id)

      recipe = Recipe.library_for(@organization).with_allergens.find_by(id: @attributes[:recipe_id].to_s)
      raise Error, :recipe_not_available unless recipe

      checks = BlockChecks.new(profile: @coach_client.client.profile, recipes: [ recipe ], sports: [])
      checks.refuse_blocked!
      checks.warnings
    end
  end
end
