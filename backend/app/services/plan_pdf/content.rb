# frozen_string_literal: true

module PlanPdf
  # The data of a printed plan (NUTRI-039), built by PlanPdf::Document and
  # drawn by PlanPdf::Renderer. Plain values only: labels that come from the
  # catalogs (sport metrics, run guides, allergens) are already localised,
  # numbers and dates are formatted by the renderer.
  #
  #   weeks → the range in slices of 7 days; `shopping` is nil without meals
  #   day.training / day.nutrition → nil when that part was not asked for
  Content = Data.define(:request, :generated_on, :header, :weeks)

  class Content
    Header = Data.define(:client, :coach, :organization, :sport, :goal, :event, :event_date)
    Week = Data.define(:number, :from, :to, :days, :shopping)
    Day = Data.define(:date, :training, :nutrition)

    # `planned`: a training plan covers the date, so no sessions means rest.
    TrainingDay = Data.define(:sessions, :planned)
    Session = Data.define(:name, :type, :sport, :duration_minutes, :notes, :exercises, :guide)
    # `metrics` → [{ key:, label:, value: }] of PrescriptionSerializer.
    Exercise = Data.define(:name, :sets, :reps, :metrics, :rest_seconds, :notes)

    # `totals` leaves out the excluded meals; nil without any meal.
    NutritionDay = Data.define(:meals, :totals, :target)
    # `excluded` → allergens of the client in the recipe: then there is no
    # recipe, quantity, macro or note.
    Meal = Data.define(:type, :time, :recipe, :servings, :ingredients, :macros, :notes, :excluded)
    Ingredient = Data.define(:food_id, :name, :grams, :note)
    # `complete` is false when a recipe lacks its kcal.
    Macros = Data.define(:kcal, :protein, :carbs, :fat, :complete)

    # `unlisted` → recipes that don't say their ingredients.
    Shopping = Data.define(:items, :unlisted)
    ShoppingItem = Data.define(:name, :grams)
  end
end
