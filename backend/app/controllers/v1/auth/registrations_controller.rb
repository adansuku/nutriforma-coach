# frozen_string_literal: true

module V1
  module Auth
    # POST /v1/auth/register — creates an account. Public.
    # devise-jwt issues the token in the Authorization header on success.
    class RegistrationsController < Devise::RegistrationsController
      skip_forgery_protection # stateless JSON API (JWT)
      respond_to :json

      # Sign in without touching the session (API-only + JWT).
      def create
        build_resource(sign_up_params)

        if resource.save
          sign_in(resource_name, resource, store: false)
          render json: { user: UserSerializer.call(resource) }, status: :created
        else
          render json: { error: resource.errors.full_messages.to_sentence }, status: :unprocessable_content
        end
      end

      private

      def sign_up_params
        params.require(:user).permit(:email, :password, :name)
      end
    end
  end
end
