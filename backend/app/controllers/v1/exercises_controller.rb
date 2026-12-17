# frozen_string_literal: true

module V1
  # Read-only exercise catalog. Only published global records are exposed:
  # a private library item (NUTRI-045) is a 404.
  # GET /v1/exercises · GET /v1/exercises/:id
  class ExercisesController < BaseController
    def index
      exercises = ExercisesQuery.new.call(filter_params)
      render json: exercises.map { |e| ExerciseSerializer.call(e) }, status: :ok
    end

    def show
      exercise = Exercise.global.published.find(params[:id])
      render json: ExerciseSerializer.call(exercise), status: :ok
    end

    private

    def filter_params
      params.permit(:sport, :equipment, :level, :muscle_group)
    end
  end
end
