# frozen_string_literal: true

module V1
  # Read-only sports catalog (NUTRI-049). Active sports only, by position.
  # GET /v1/sports
  class SportsController < BaseController
    def index
      render json: Sport.active.ordered.map { |s| SportSerializer.call(s) }, status: :ok
    end
  end
end
