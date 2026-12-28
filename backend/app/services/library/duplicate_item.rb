# frozen_string_literal: true

module Library
  # Copies a library item into an organization (NUTRI-045): from the global
  # catalog or from the organization's own library (the caller only passes
  # items found in `Model.library_for(organization)`). The copy is a `draft`
  # of the organization, created by the user, keeps a pointer to its source
  # (`copied_from_id`) and drops the AI traceability; every other attribute,
  # the name included, is kept. A recipe also copies its ingredients (the
  # same foods, global ones stay referenced) and gets its macros computed
  # from them. Raises ActiveRecord::RecordInvalid; nothing is saved on error.
  class DuplicateItem
    def self.call(source, organization:, user:)
      new(source, organization: organization, user: user).call
    end

    def initialize(source, organization:, user:)
      @source = source
      @organization = organization
      @user = user
    end

    def call
      copy = @source.dup
      copy.assign_attributes(organization: @organization, created_by: @user, copied_from_id: @source.id,
                             status: "draft", ai_origin: nil)
      # The source's photo was accepted already (an approved AI image is http in development).
      copy.trusted_image_url = true if copy.respond_to?(:trusted_image_url=)
      ActiveRecord::Base.transaction do
        copy.save!
        copy_ingredients(copy) if copy.is_a?(Recipe)
      end
      copy
    end

    private

    def copy_ingredients(copy)
      @source.recipe_foods.each do |recipe_food|
        RecipeFood.create!(recipe: copy, food_id: recipe_food.food_id,
                           quantity_g: recipe_food.quantity_g, note: recipe_food.note)
      end
      RecomputeRecipeMacros.for_recipe(copy)
    end
  end
end
