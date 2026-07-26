# frozen_string_literal: true

module V1
  module Auth
    # POST /v1/auth/login — signs in. Public.
    # DELETE /v1/auth/logout — revokes the token.
    # devise-jwt dispatches the token in the Authorization header on success.
    class SessionsController < Devise::SessionsController
      skip_forgery_protection # stateless JSON API (JWT)
      respond_to :json

      # Authenticate by credentials without touching the session (API + JWT).
      def create
        user = User.find_for_database_authentication(email: sign_in_params[:email])

        if user&.valid_password?(sign_in_params[:password])
          sign_in(user, store: false)
          render json: { user: UserSerializer.call(user) }, status: :ok
        else
          render json: { error: I18n.t("devise.failure.invalid", authentication_keys: "Email") },
                 status: :unauthorized
        end
      end

      private

      def sign_in_params
        params.require(:user).permit(:email, :password)
      end

      def respond_to_on_destroy(*)
        head :no_content
      end
    end
  end
end
