# frozen_string_literal: true

# Filters published global exercises by optional query params (never a
# private library item, NUTRI-045).
#
# `alternative_to` (an Exercise, NUTRI-114) lists what can replace it, by
# name: same muscle group, of its sport, "general" or without sport, without
# the exercise itself. An exercise the engine may prescribe is only replaced
# by others it may prescribe, so unreviewed catalog content never enters an
# engine plan through a substitution.
# See docs/03-api/contrato-api.md → GET /exercises.
class ExercisesQuery
  def initialize(relation = Exercise.global.published)
    @relation = relation
  end

  def call(filters = {})
    scope = @relation
    scope = scope.where(sport: filters[:sport]) if filters[:sport].present?
    scope = scope.where(equipment: filters[:equipment]) if filters[:equipment].present?
    scope = scope.where(level: filters[:level]) if filters[:level].present?
    scope = scope.where(muscle_group: filters[:muscle_group]) if filters[:muscle_group].present?
    scope = alternatives(scope, filters[:alternative_to]) if filters[:alternative_to]
    scope
  end

  private

  def alternatives(scope, exercise)
    scope = scope.where(muscle_group: exercise.muscle_group, sport: [ nil, GenerateTrainingPlan::GENERIC_SPORT, exercise.sport ].uniq)
                 .where.not(id: exercise.id)
    scope = scope.where(engine_candidate: true) if exercise.global? && exercise.engine_candidate
    scope.order(:name, :id)
  end
end
