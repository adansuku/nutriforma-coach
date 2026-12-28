# frozen_string_literal: true

# Filters published global exercises by optional query params (never a
# private library item, NUTRI-045). `sport` includes the content it shares
# (Sport.content_keys: gym also lists strength).
#
# `alternative_to` (an Exercise, NUTRI-114) lists what can replace it, by
# name: same muscle group, of its sport (or one whose content it shares),
# "general" or without sport, without the exercise itself. An exercise the
# engine may prescribe is only replaced by others it may prescribe, so
# «Cambiar» never offers unreviewed catalog content in an engine plan.
# See docs/03-api/contrato-api.md → GET /exercises.
class ExercisesQuery
  def initialize(relation = Exercise.global.published)
    @relation = relation
  end

  def call(filters = {})
    scope = @relation
    scope = scope.where(sport: Sport.content_keys(filters[:sport])) if filters[:sport].present?
    scope = scope.where(equipment: filters[:equipment]) if filters[:equipment].present?
    scope = scope.where(level: filters[:level]) if filters[:level].present?
    scope = scope.where(muscle_group: filters[:muscle_group]) if filters[:muscle_group].present?
    scope = alternatives(scope, filters[:alternative_to]) if filters[:alternative_to]
    scope
  end

  private

  def alternatives(scope, exercise)
    sports = [ nil, GenerateTrainingPlan::GENERIC_SPORT, *Sport.content_keys(exercise.sport) ].uniq
    scope = scope.where(muscle_group: exercise.muscle_group, sport: sports).where.not(id: exercise.id)
    scope = scope.where(engine_candidate: true) if exercise.global? && exercise.engine_candidate
    scope.order(:name, :id)
  end
end
