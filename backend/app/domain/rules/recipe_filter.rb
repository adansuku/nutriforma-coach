# frozen_string_literal: true

module Rules
  # Decides whether a recipe candidate is eligible for a user's declared
  # diet and allergies. Pure Ruby: no DB. See motor-reglas.md and
  # context/changes/archive/NUTRI-022.
  #
  # A `recipe` candidate responds to: tags (array), allergens (array — the
  # union of its ingredient foods' allergens, computed by the caller).
  class RecipeFilter
    # A recipe tagged "vegan" satisfies "vegetarian" even when the seed
    # doesn't repeat the tag on every vegan recipe (a vegan dish is
    # nutritionally a subset of vegetarian) — a domain rule, not something
    # the catalog data must guarantee by repetition. Maps a diet
    # preference to the recipe tags that would satisfy it.
    SATISFIED_BY = {
      "vegetarian" => %w[vegetarian vegan],
      "vegan" => %w[vegan],
      "gluten_free" => %w[gluten_free],
      "lactose_free" => %w[lactose_free]
    }.freeze

    def initialize(diet_prefs: [], allergies: [])
      @diet_prefs = diet_prefs
      @allergies = allergies
    end

    def eligible?(recipe)
      no_allergens?(recipe) && meets_diet?(recipe)
    end

    private

    def no_allergens?(recipe)
      (Array(recipe.allergens) & @allergies).empty?
    end

    # The recipe must satisfy every *known* diet preference the user
    # declared. An unknown value (legacy free text stored before the closed
    # list existed) is ignored — fail-open, same as Rules::InjuryZoneMap —
    # instead of excluding the whole catalog.
    def meets_diet?(recipe)
      tags = Array(recipe.tags)
      Array(@diet_prefs).filter_map { |pref| SATISFIED_BY[pref] }.all? { |accepted| accepted.intersect?(tags) }
    end
  end
end
