# frozen_string_literal: true

module V1
  # Injuries of the authenticated user's profile.
  # POST/GET /v1/profiles/injuries · DELETE /v1/profiles/injuries/:id
  class InjuriesController < BaseController
    after_action :verify_authorized

    def index
      authorize profile, :show?, policy_class: ProfilePolicy
      render json: profile.injuries.map { |i| InjurySerializer.call(i) }, status: :ok
    end

    def create
      authorize profile, :update?, policy_class: ProfilePolicy
      injury = profile.injuries.create!(injury_params)
      Notify::ToCoach.call(client: current_user, kind: "injury_reported", dedupe_key: "injury_reported:#{injury.id}",
                           payload: { injury_id: injury.id, area: injury.area })
      enqueue_regeneration
      render json: InjurySerializer.call(injury), status: :created
    end

    def destroy
      injury = profile.injuries.find(params[:id])
      authorize injury
      injury.destroy!
      enqueue_regeneration
      head :no_content
    end

    private

    def profile
      @profile ||= current_user.profile || (raise ActiveRecord::RecordNotFound)
    end

    # R11 (safety) must apply as soon as an injury is declared or resolved,
    # not wait for the next check-in (NUTRI-021). Only when a training plan
    # already exists — otherwise there's nothing to regenerate yet.
    def enqueue_regeneration
      return unless current_user.training_plans.exists?

      RegenerateWeeklyPlansJob.perform_later(current_user.id, reason: "injury_changed")
    end

    def injury_params
      params.require(:injury).permit(:area, :note)
    end
  end
end
