# frozen_string_literal: true

module V1
  # Read-only exercise catalog. Only published global records are exposed:
  # a private library item (NUTRI-045) is a 404, unless it is in one of the
  # user's own sessions (NUTRI-048: their coach planned it for them).
  # GET /v1/exercises · GET /v1/exercises/:id
  class ExercisesController < BaseController
    def index
      filters = filter_params.to_h.symbolize_keys
      filters[:alternative_to] = visible_exercises.find(params[:alternative_to].to_s) if params[:alternative_to].present?
      exercises = ExercisesQuery.new.call(filters)
      render json: exercises.map { |e| ExerciseSerializer.call(e) }, status: :ok
    end

    def show
      exercise = visible_exercises.find(params[:id])
      render json: ExerciseSerializer.detail(exercise), status: :ok
    end

    private

    def visible_exercises
      Exercise.global.published.or(Exercise.where(id: own_exercise_ids))
    end

    def own_exercise_ids
      SessionExercise.joins(session: :training_plan).where(training_plans: { user_id: current_user.id })
                     .select(:exercise_id)
    end

    def filter_params
      params.permit(:sport, :equipment, :level, :muscle_group)
    end
  end
end
