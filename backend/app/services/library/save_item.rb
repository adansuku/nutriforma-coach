# frozen_string_literal: true

module Library
  # Creates or updates an organization's private library item (NUTRI-045):
  # an Exercise, Recipe or Food. Authorization happens before (LibraryItemPolicy);
  # this only applies what the library forces:
  #   - create: the item belongs to the organization, `created_by` is the user,
  #     and it starts as `draft` unless a status is given;
  #   - foods: `source` is always "own";
  #   - exercises/recipes: a new `image_url` is the coach's own photo
  #     (`image_origin: "own"`, without the old photo's credit unless one is
  #     given); the same one resubmitted by the form keeps its origin, so an
  #     approved AI image (NUTRI-058) stays `ai`;
  #   - recipes: `ingredients` (when given, even empty) replace the recipe's
  #     foods, which must be in the organization's library; the per-serving
  #     macros are always recomputed from them (RecomputeRecipeMacros);
  #   - foods: a change of per-100 g macros recomputes the private recipes
  #     using the food.
  # Raises ActiveRecord::RecordInvalid; nothing is saved on error.
  class SaveItem
    # `ingredients`: nil (keep the recipe's foods) or an Array of hashes
    # { food_id:, quantity_g:, note: }.
    def self.create(model, organization:, user:, attributes:, ingredients: nil)
      item = model.new(organization: organization, created_by: user, status: "draft")
      new(item, attributes: attributes, ingredients: ingredients).call
    end

    def self.update(item, attributes:, ingredients: nil)
      new(item, attributes: attributes, ingredients: ingredients).call
    end

    def initialize(item, attributes:, ingredients: nil)
      @item = item
      @attributes = attributes.to_h.symbolize_keys
      @ingredients = ingredients
    end

    def call
      assign
      ActiveRecord::Base.transaction do
        @item.save!
        after_save
      end
      @item
    end

    private

    def assign
      @item.assign_attributes(@attributes)
      @item.source = "own" if @item.is_a?(Food)
      assign_own_image if @item.respond_to?(:image_origin) && @attributes[:image_url].present?
    end

    def assign_own_image
      return unless @item.image_url_changed?

      @item.image_origin = "own"
      @item.image_credit = nil unless @attributes.key?(:image_credit)
    end

    def after_save
      case @item
      when Recipe
        ReplaceIngredients.new(@item, @ingredients).call unless @ingredients.nil?
        RecomputeRecipeMacros.for_recipe(@item)
      when Food
        RecomputeRecipeMacros.for_food(@item) if @item.saved_change_to_macros?
      end
    end
  end
end
