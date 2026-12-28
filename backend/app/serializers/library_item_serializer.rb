# frozen_string_literal: true

# An item of an organization's library (NUTRI-045): exercise, recipe or food,
# global or private. Its catalog fields plus the library ones (status,
# origin, ownership, the requesting user's `favorite`). A recipe's `detail`
# adds its ingredients. The athlete-facing serializers stay untouched.
# See docs/03-api/contrato-api.md → Library.
class LibraryItemSerializer
  KIND_FIELDS = {
    "Exercise" => %i[id name type muscle_group equipment sport level metrics video_url instructions
                     image_url image_origin image_credit],
    "Recipe" => %i[id name base_servings instructions kcal protein carbs fat fiber_g tags
                   image_url image_origin image_credit],
    "Food" => FoodSerializer::FIELDS
  }.freeze
  LIBRARY_FIELDS = %i[status organization_id created_by_id copied_from_id].freeze

  def self.call(item, favorite:)
    KIND_FIELDS.fetch(item.class.name).index_with { |field| item.public_send(field) }
               .merge(LIBRARY_FIELDS.index_with { |field| item.public_send(field) })
               .merge(origin: item.global? ? "global" : "organization", favorite: favorite,
                      updated_at: item.updated_at.iso8601)
               .merge(item.is_a?(Recipe) ? { allergens: recipe_allergens(item) } : {})
  end

  # Recipe with its ingredients; other kinds are the same as `call`.
  def self.detail(item, favorite:)
    body = call(item, favorite: favorite)
    return body unless item.is_a?(Recipe)

    body.merge(foods: item.recipe_foods.map do |recipe_food|
      { food: FoodSerializer.call(recipe_food.food), quantity_g: recipe_food.quantity_g, note: recipe_food.note }
    end)
  end

  # The virtual attribute of Recipe.with_allergens when loaded with it,
  # otherwise the union of the ingredient foods' allergens.
  def self.recipe_allergens(recipe)
    allergens = recipe.has_attribute?(:allergens) ? recipe[:allergens] : recipe.recipe_foods.flat_map { |rf| rf.food.allergens }
    Array(allergens).compact.uniq.sort
  end
  private_class_method :recipe_allergens
end
