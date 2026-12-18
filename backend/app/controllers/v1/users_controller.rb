# frozen_string_literal: true

module V1
  # /v1/users/me: the authenticated user and their account rights (GDPR,
  # NUTRI-034): disclaimer acceptance, data export and account deletion.
  class UsersController < BaseController
    # GET /v1/users/me
    def me
      render json: UserSerializer.call(current_user), status: :ok
    end

    # PUT /v1/users/me/disclaimer { version, accepted_at } — syncs the
    # medical-notice acceptance stored on the device (NUTRI-035).
    def disclaimer
      accepted_at = parse_time(params[:accepted_at])
      version = Integer(params[:version].to_s, 10, exception: false)
      return render_invalid_disclaimer unless User::DISCLAIMER_VERSIONS.cover?(version) && accepted_at

      current_user.update!(disclaimer_version: version, disclaimer_accepted_at: accepted_at)
      render json: UserSerializer.call(current_user), status: :ok
    end

    # GET /v1/users/me/export
    def export
      render json: ExportUserData.new(current_user).call, status: :ok
    end

    # DELETE /v1/users/me { password }
    def destroy
      DeleteAccount.new(user: current_user, password: params[:password]).call
      head :no_content
    rescue DeleteAccount::Refused => e
      render json: { error: e.message }, status: :unprocessable_content
    end

    private

    def parse_time(value)
      Time.iso8601(value.to_s)
    rescue ArgumentError
      nil
    end

    def render_invalid_disclaimer
      render json: { error: I18n.t("users.errors.invalid_disclaimer") }, status: :unprocessable_content
    end
  end
end
