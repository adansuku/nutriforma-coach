# frozen_string_literal: true

module V1
  module Auth
    # POST /v1/auth/register — creates an account. Public.
    # devise-jwt issues the token in the Authorization header on success.
    # `role` (athlete | coach), `organization_name` and `invitation_token`
    # are handled by RegisterUser (NUTRI-043).
    class RegistrationsController < Devise::RegistrationsController
      skip_forgery_protection # stateless JSON API (JWT)
      respond_to :json

      # Sign in without touching the session (API-only + JWT).
      def create
        user = RegisterUser.new(sign_up_params.merge(role: requested_role)).call
        sign_in(resource_name, user, store: false)
        render json: { user: UserSerializer.call(user) }, status: :created
      rescue ActiveRecord::RecordInvalid => e
        render json: { error: e.record.errors.full_messages.to_sentence }, status: :unprocessable_content
      end

      private

      def sign_up_params
        params.require(:user).permit(:email, :password, :name, :organization_name, :invitation_token)
      end

      # Read as a plain value (never mass-assigned): RegisterUser only
      # accepts User::ROLES and rejects anything else with a 422.
      def requested_role
        params.require(:user)[:role].to_s
      end
    end
  end
end
