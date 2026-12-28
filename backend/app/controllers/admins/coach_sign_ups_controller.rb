# frozen_string_literal: true

module Admins
  # Public coach sign-up (NUTRI-100): GET/POST /admin/sign_up creates the
  # account and its organization and leaves the web session started.
  class CoachSignUpsController < WebController
    include Backoffice::CoachSignIn

    layout "backoffice_auth"
    before_action :redirect_signed_in

    def new
      @form = CoachSignUpForm.new
    end

    def create
      @form = CoachSignUpForm.new(sign_up_params)
      user = @form.register(role: "coach")
      return render :new, status: :unprocessable_content unless user

      start_coach_session(user)
      redirect_to backoffice_panel_root_path, status: :see_other, notice: t("backoffice.auth.sign_up.welcome")
    end

    private

    def redirect_signed_in
      return redirect_to(backoffice_panel_root_path) if current_coach

      redirect_to(backoffice_dashboard_path) if current_admin
    end

    def sign_up_params
      params.expect(sign_up: %i[name email password organization_name consent])
    end
  end
end
