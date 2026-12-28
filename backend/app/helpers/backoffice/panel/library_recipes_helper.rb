# frozen_string_literal: true

module Backoffice
  module Panel
    # Display helpers of the coach panel's recipe library (NUTRI-052). Every
    # label comes from i18n; tags use `backoffice.values.recipe_tag`,
    # allergens `backoffice.panel.common.values.allergy`. Macros are shown
    # as stored (computed by the backend), never recalculated here.
    module LibraryRecipesHelper
      RECIPES_SCOPE = "backoffice.panel.library.recipes"
      DIET_TAGS = Profile::DIET_PREFS
      # Kept short so the summary line fits a row: kcal and the three macros.
      SUMMARY_MACROS = %i[kcal protein carbs fat].freeze

      # The tag chips of the form, grouped: diet, franja (meal slot) and the
      # rest of the known vocabulary (microbiota).
      def recipe_tag_groups
        {
          diet: DIET_TAGS,
          meal: Recipe::MEAL_TAGS,
          microbiota: Recipe::TAGS - DIET_TAGS - Recipe::MEAL_TAGS
        }
      end

      def recipe_tag_label(tag)
        value_label(:recipe_tag, tag)
      end

      def recipe_allergen_label(allergen)
        t("backoffice.panel.common.values.allergy.#{allergen}", default: allergen.to_s)
      end

      def recipe_meal_type_options
        Recipe::MEAL_TAGS.map { |meal| [ recipe_tag_label(meal), meal ] }
      end

      # One macro of a recipe, per serving: "520 kcal", "P 32 g"… nil when
      # the recipe has no value for it.
      def recipe_macro(recipe, macro)
        value = recipe.public_send(macro == :fiber ? :fiber_g : macro)
        return if value.nil?

        t("#{RECIPES_SCOPE}.macros.#{macro}", value: recipe_number(value))
      end

      # "520 kcal · P 32 g · C 45 g · G 18 g" (missing values skipped), or
      # «Sin kcal» when nothing is known.
      def recipe_macros_line(recipe)
        parts = SUMMARY_MACROS.filter_map { |macro| recipe_macro(recipe, macro) }
        parts.empty? ? t("#{RECIPES_SCOPE}.macros.none") : parts.join(t("backoffice.panel.common.separator"))
      end

      # Per-100 g summary of a food in the picker and the ingredient rows.
      def recipe_food_line(food)
        values = { kcal: food.kcal_100g, protein: food.protein_100g, carbs: food.carbs_100g, fat: food.fat_100g }
        parts = values.filter_map do |macro, value|
          t("#{RECIPES_SCOPE}.macros.#{macro}", value: recipe_number(value)) unless value.nil?
        end
        return if parts.empty?

        t("#{RECIPES_SCOPE}.per_100g", macros: parts.join(t("backoffice.panel.common.separator")))
      end

      # Up to one decimal, in the locale's format (12.0 → "12", 12.5 → "12,5").
      def recipe_number(value)
        number_with_precision(value, precision: 1, strip_insignificant_zeros: true)
      end
    end
  end
end
