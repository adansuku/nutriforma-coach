# frozen_string_literal: true

module V1
  # Injuries of the authenticated user's profile.
  # POST/GET /v1/profiles/injuries · DELETE /v1/profiles/injuries/:id
  class InjuriesController < BaseController
    def index
      render json: profile.injuries.map { |i| InjurySerializer.call(i) }, status: :ok
    end

    def create
      injury = profile.injuries.create!(injury_params)
      render json: InjurySerializer.call(injury), status: :created
    end

    def destroy
      profile.injuries.find(params[:id]).destroy!
      head :no_content
    end

    private

    def profile
      @profile ||= current_user.profile || (raise ActiveRecord::RecordNotFound)
    end

    def injury_params
      params.require(:injury).permit(:area, :note)
    end
  end
end
