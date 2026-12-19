# frozen_string_literal: true

module PlanPdf
  # Grams of each food the printed days need (NUTRI-039), by name. Built from
  # the same ingredients the meals print, so a meal left out for an allergen
  # is not bought either. `grams` is nil when no recipe says how much.
  class ShoppingList
    # → Content::Shopping, nil when no day has a meal to cook.
    def self.call(days)
      meals = days.flat_map { |day| day.nutrition&.meals.to_a }.reject(&:excluded)
      return if meals.empty?

      listed, unlisted = meals.partition { |meal| meal.ingredients.any? }
      Content::Shopping.new(items: items(listed.flat_map(&:ingredients)), unlisted: unlisted.map(&:recipe).uniq.sort)
    end

    def self.items(ingredients)
      ingredients.group_by(&:food_id).values.map do |rows|
        Content::ShoppingItem.new(name: rows.first.name, grams: rows.filter_map(&:grams).sum.then { |sum| sum if sum.positive? })
      end.sort_by { |item| I18n.transliterate(item.name).downcase }
    end
    private_class_method :items
  end
end
