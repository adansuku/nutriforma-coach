# frozen_string_literal: true

# Serializer for a food (docs/03-api → nested in recipe detail).
class FoodSerializer
  FIELDS = %i[id name kcal_100g protein_100g carbs_100g fat_100g fiber_100g allergens tags household_unit].freeze

  def self.call(food)
    FIELDS.index_with { |field| food.public_send(field) }
  end
end
