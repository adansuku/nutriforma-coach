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
      # Regenerates the active week only when a generation field changed
      # (NUTRI-021/NUTRI-023); see UpdateProfile.
      UpdateProfile.new(current_profile, profile_params).call
      render json: ProfileSerializer.call(current_profile), status: :ok
    end

    private

    def current_profile
      @current_profile ||= current_user.profile || (raise ActiveRecord::RecordNotFound)
    end

    def profile_params
      params.require(:profile).permit(
        :age, :sex, :weight, :height, :body_fat_pct, :goal, :sport, :level,
        :days_per_week, :session_minutes, :equipment, :food_aversions, :secondary_goal, diet_prefs: [], allergies: [],
        meal_times: {}
      )
    end
  end
end
