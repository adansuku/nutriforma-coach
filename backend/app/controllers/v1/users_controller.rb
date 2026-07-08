# frozen_string_literal: true

module V1
  # GET /v1/users/me — returns the authenticated user.
  class UsersController < BaseController
    def me
      render json: UserSerializer.call(current_user), status: :ok
    end
  end
end
