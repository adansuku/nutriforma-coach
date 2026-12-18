# frozen_string_literal: true

module Ai
  # Saves one validated AI item (an Ai::Validators::Outcome) as a library
  # draft (NUTRI-055), with `ai_origin` pointing at its generation.
  #   organization → Library::SaveItem.create (draft, created_by = requester,
  #                  ingredients checked against its library, macros computed);
  #   staff (none)  → a global draft with no author; a recipe's macros are
  #                  computed from its ingredients all the same.
  # Raises ActiveRecord::RecordInvalid; nothing is saved on error.
  class SaveDraft
    def initialize(generation)
      @generation = generation
    end

    def call(outcome)
      attributes = outcome.attributes.merge(ai_origin: ai_origin)
      if @generation.organization
        Library::SaveItem.create(@generation.item_model, organization: @generation.organization, user: @generation.user,
                                                         attributes: attributes, ingredients: outcome.ingredients)
      else
        create_global(attributes, outcome.ingredients)
      end
    end

    private

    def create_global(attributes, ingredients)
      ActiveRecord::Base.transaction do
        item = @generation.item_model.create!(attributes.merge(status: "draft", organization: nil, created_by: nil))
        next item unless item.is_a?(Recipe)

        ingredients.each { |row| RecipeFood.create!(recipe: item, food_id: row[:food_id], quantity_g: row[:quantity_g]) }
        Library::RecomputeRecipeMacros.new(item).store
        item
      end
    end

    def ai_origin
      @ai_origin ||= { "generation_id" => @generation.id, "model" => @generation.model,
                       "prompt_version" => Prompts::PROMPT_VERSION, "generated_at" => Time.current.iso8601 }
    end
  end
end
