# frozen_string_literal: true

module Ai
  # Library recipes a nutrition block brief may use (NUTRI-056): the
  # published recipes of the organization's library (global published + its
  # own published) with kcal > 0 (the backend scales servings by kcal), with
  # their allergens (Recipe.with_allergens), kept by Rules::RecipeFilter for
  # the brief's diet and forbidden allergens (excluded + diet-implied).
  # At most LIMIT, by name.
  class CandidateRecipes
    LIMIT = 150

    def self.for(organization:, brief:)
      new(organization: organization, brief: brief).call
    end

    def initialize(organization:, brief:)
      @organization = organization
      @filter = Rules::RecipeFilter.new(diet_prefs: brief.diet, allergies: brief.forbidden_allergens)
    end

    def call
      Recipe.library_for(@organization).published.with_allergens.where("recipes.kcal > 0")
            .order(:name, :id).to_a
            .select { |recipe| @filter.eligible?(recipe) }
            .first(LIMIT)
    end
  end
end
