# frozen_string_literal: true

module Admins
  # One login for the whole /admin site (NUTRI-073). Staff (Admin) are tried
  # first through the normal Devise flow; if that fails, an organization
  # member (User with a membership) signs in to the coach panel through the
  # Warden scope `:coach` (cookie session, no JWT). A valid athlete account
  # without memberships is told to use the app. Signing in with one account
  # type signs the other one out; signing out clears both. Staff support mode
  # (NUTRI-075) never survives a sign-in, and signing out records its exit.
  class SessionsController < Devise::SessionsController
    include Backoffice::SupportSession

    prepend_before_action :redirect_signed_in_coach, only: :new

    def create
      if warden.authenticate?(auth_options)
        warden.logout(:coach)
        session.delete(KEY)
        return super
      end

      user = authenticated_user
      return super unless user # Replays Devise's failure: «Email o contraseña no válidos.»
      return render_app_only_account unless user.memberships.exists?

      sign_in_coach(user)
    end

    def destroy
      coach_signed_in = current_coach.present?
      end_support_session(current_admin)
      warden.logout(:coach)
      signed_out = sign_out # Every Devise scope; resets the session.
      set_flash_message!(:notice, :signed_out) if signed_out || coach_signed_in
      respond_to_on_destroy(non_navigational_status: :no_content)
    end

    private

    def redirect_signed_in_coach
      redirect_to backoffice_panel_root_path if current_coach
    end

    # Same lookup and checks as Devise's database strategy (stripped,
    # case-insensitive email; valid_for_authentication? keeps future
    # lockable/confirmable modules in force).
    def authenticated_user
      user = User.find_for_authentication(email: sign_in_params[:email].to_s)
      return unless user

      password = sign_in_params[:password].to_s
      user if user.valid_for_authentication? { user.valid_password?(password) }
    end

    # Remember-me is ignored for coach accounts: session cookie only (provisional).
    def sign_in_coach(user)
      warden.logout(:admin)
      session.delete(KEY) # Not reset by logging one scope out.
      expire_data_after_sign_in!
      warden.set_user(user, scope: :coach, event: :authentication)
      redirect_to backoffice_panel_root_path, status: :see_other, notice: I18n.t("devise.sessions.signed_in")
    end

    def render_app_only_account
      self.resource = resource_class.new(email: sign_in_params[:email])
      flash.now[:alert] = I18n.t("backoffice.auth.app_only_account")
      render :new, status: :unprocessable_content
    end

    # A coach-only session is not a Devise mapping: count it so its sign-out
    # still clears the scope instead of answering "already signed out".
    def all_signed_out?
      super && current_coach.blank?
    end
  end
end
