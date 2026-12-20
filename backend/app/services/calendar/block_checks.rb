# frozen_string_literal: true

module Calendar
  # What applying a block means for this client (NUTRI-048), from their
  # profile (none → nothing to check):
  #   blocked  → [{ code: "allergen_conflict", recipe_id:, recipe_name:,
  #              allergens:, message: }] a recipe holds an allergen the
  #              client declared: the apply is refused (422), a dry run
  #              lists it;
  #   warnings → [{ code: "diet_mismatch", recipe_id:, recipe_name:,
  #              diet_prefs:, message: }] a recipe misses one of the
  #              client's diets (same rule as the generator,
  #              Rules::RecipeFilter), and [{ code: "sport_mismatch",
  #              sport:, client_sport:, message: }] a training block of
  #              another sport (not one whose content the client's shares,
  #              Sport.content_keys). Warnings never stop the apply.
  class BlockChecks
    def initialize(profile:, recipes:, sports:)
      @profile = profile
      @recipes = recipes
      @sports = sports
    end

    def blocked
      return [] unless @profile

      @blocked ||= @recipes.filter_map do |recipe|
        allergens = (Array(recipe.allergens) & Array(@profile.allergies)).sort
        next if allergens.empty?

        recipe_entry("allergen_conflict", recipe, allergens: allergens,
                                                  message: I18n.t("calendar.blocked.allergen_conflict",
                                                                  recipe: recipe.name, allergens: allergens.join(", ")))
      end
    end

    # Raises Calendar::Error allergen_conflict (details: { blocked: }) when
    # any recipe is blocked.
    def refuse_blocked!
      return if blocked.empty?

      raise Error.new(:allergen_conflict, details: { blocked: blocked },
                                          recipes: blocked.map { |entry| entry[:recipe_name] }.join(", "))
    end

    def warnings
      return [] unless @profile

      @warnings ||= diet_warnings + sport_warnings
    end

    private

    def diet_warnings
      @recipes.filter_map do |recipe|
        missed = Array(@profile.diet_prefs).reject { |pref| Rules::RecipeFilter.new(diet_prefs: [ pref ]).eligible?(recipe) }
        next if missed.empty?

        recipe_entry("diet_mismatch", recipe, diet_prefs: missed,
                                              message: I18n.t("calendar.warnings.diet_mismatch", recipe: recipe.name))
      end
    end

    def sport_warnings
      client_sport = @profile.sport
      return [] if client_sport.blank?

      (@sports - Sport.content_keys(client_sport)).map do |sport|
        { code: "sport_mismatch", sport: sport, client_sport: client_sport,
          message: I18n.t("calendar.warnings.sport_mismatch", sport: Sport.name_for(sport),
                                                              client_sport: Sport.name_for(client_sport)) }
      end
    end

    def recipe_entry(code, recipe, **extra)
      { code: code, recipe_id: recipe.id, recipe_name: recipe.name, **extra }
    end
  end
end
