# frozen_string_literal: true

# Filters published exercises by optional query params.
# See docs/03-api/contrato-api.md → GET /exercises.
class ExercisesQuery
  def initialize(relation = Exercise.published)
    @relation = relation
  end

  def call(filters = {})
    scope = @relation
    scope = scope.where(sport: filters[:sport]) if filters[:sport].present?
    scope = scope.where(equipment: filters[:equipment]) if filters[:equipment].present?
    scope = scope.where(level: filters[:level]) if filters[:level].present?
    scope = scope.where(muscle_group: filters[:muscle_group]) if filters[:muscle_group].present?
    scope
  end
end
