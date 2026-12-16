# frozen_string_literal: true

module V1
  # Profile of the authenticated user (initial questionnaire).
  # POST /v1/profiles · GET /v1/profiles/me · PUT /v1/profiles
  class ProfilesController < BaseController
    after_action :verify_authorized

    def create
      profile = current_user.build_profile(profile_params)
      authorize profile
      profile.save!
      render json: ProfileSerializer.call(profile), status: :created
    end

    def show
      authorize current_profile
      render json: ProfileSerializer.call(current_profile), status: :ok
    end

    def update
      authorize current_profile
      current_profile.update!(profile_params)
      # Regenerates the active week in place (NUTRI-021): a profile edit
      # (equipment, days_per_week, goal...) should take effect without
      # waiting for the next check-in. Only when a plan already exists —
      # create (first-time profile) is a separate, user-initiated "generate
      # my plan" action, not an edit of an existing one.
      RegenerateWeeklyPlansJob.perform_later(current_user.id, reason: "profile_changed") if has_plans?
      render json: ProfileSerializer.call(current_profile), status: :ok
    end

    private

    def current_profile
      @current_profile ||= current_user.profile || (raise ActiveRecord::RecordNotFound)
    end

    def has_plans?
      current_user.nutrition_plans.exists? || current_user.training_plans.exists?
    end

    def profile_params
      params.require(:profile).permit(
        :age, :sex, :weight, :height, :body_fat_pct, :goal, :sport, :level,
        :days_per_week, :session_minutes, :equipment, diet_prefs: [], allergies: []
      )
    end
  end
end
