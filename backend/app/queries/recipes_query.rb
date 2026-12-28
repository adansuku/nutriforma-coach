# frozen_string_literal: true

# Filters published global recipes by optional query params (never a
# private library item, NUTRI-045).
# See docs/03-api/contrato-api.md → GET /recipes.
class RecipesQuery
  def initialize(relation = Recipe.global.published)
    @relation = relation
  end

  def call(filters = {})
    scope = @relation
    scope = scope.where("tags @> ARRAY[?]::varchar[]", tags_array(filters[:tags])) if filters[:tags].present?
    scope = scope.where(kcal: ..filters[:kcal_max].to_i) if filters[:kcal_max].present?
    scope
  end

  private

  def tags_array(tags)
    tags.is_a?(Array) ? tags : tags.to_s.split(",")
  end
end
