# frozen_string_literal: true

module Backoffice
  # Exercise catalog management.
  class ExercisesController < BaseController
    before_action :set_exercise, only: %i[edit update destroy]

    def index
      @filter = params[:filter]
      @exercises = filtered_exercises.order(:name)
    end

    def new
      @exercise = Exercise.new(status: "draft")
    end

    def edit; end

    def create
      @exercise = Exercise.new(exercise_params)
      if @exercise.save
        redirect_to backoffice_exercises_path, notice: t("backoffice.exercises.created")
      else
        render :new, status: :unprocessable_content
      end
    end

    def update
      if @exercise.update(exercise_params)
        redirect_to backoffice_exercises_path, notice: t("backoffice.exercises.updated")
      else
        render :edit, status: :unprocessable_content
      end
    end

    # An item still used (by a plan, a recipe or a block) is kept: say so.
    def destroy
      if ::Library::DestroyItem.call(@exercise)
        redirect_to backoffice_exercises_path, notice: t("backoffice.exercises.destroyed")
      else
        redirect_to backoffice_exercises_path, alert: t("backoffice.exercises.in_use")
      end
    end

    private

    def set_exercise
      @exercise = Exercise.global.find(params[:id])
    end

    def filtered_exercises
      case @filter
      when "published" then Exercise.global.published
      when "draft" then Exercise.global.draft
      when *Sport.keys then Exercise.global.where(sport: Sport.content_keys(@filter))
      else Exercise.global
      end
    end

    # `metrics` comes from checkboxes, whose hidden field sends a blank value.
    def exercise_params
      permitted = params.require(:exercise).permit(
        :name, :type, :muscle_group, :equipment, :sport, :level,
        :video_url, :instructions, :image_url, :image_origin, :image_credit, :status, metrics: []
      )
      permitted[:metrics] = permitted[:metrics].compact_blank if permitted.key?(:metrics)
      permitted
    end
  end
end
